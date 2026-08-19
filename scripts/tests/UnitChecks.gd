class_name UnitChecks
extends Object
## 单元检查：AeroMath / FlightState / FlightIntegrator / WeatherKit /
## ThrowController / ChaseCamera / FoldLibrary 的纯函数与边界条件。
## AeroChecks 关心整段航迹，这里钉死单个函数的取值与夹紧范围。

const _WX := preload("res://scripts/world/WeatherKit.gd")


static func run() -> int:
	var failed := 0
	failed += _check("aspect_ratio_edges", _aspect_ratio_edges(), "展弦比退化未兜底")
	failed += _check("helmbold_cla_curve", _helmbold_cla_curve(), "低展弦比升力线斜率错误")
	failed += _check("induced_drag_k_clamps", _induced_drag_k_clamps(), "诱导阻力系数夹紧错误")
	failed += _check("ground_effect_curve", _ground_effect_curve(), "地效曲线错误")
	failed += _check("pitch_cm_damping", _pitch_cm_damping(), "俯仰阻尼/失速低头错误")
	failed += _check("aero_angles_signs", _aero_angles_signs(), "迎角/侧滑符号错误")
	failed += _check("ld_ratio_guard", _ld_ratio_guard(), "升阻比除零未兜底")
	failed += _check("inertia_scales_with_mass", _inertia_scales_with_mass(), "惯量未随质量线性变化")
	failed += _check("flight_state_distance", _flight_state_distance(), "水平距离不该含高度")
	failed += _check("flight_state_clone", _flight_state_clone(), "clone_from 未完整拷贝")
	failed += _check("integrator_noop", _integrator_noop(), "未起飞/零步长仍在积分")
	failed += _check("integrator_helpers", _integrator_helpers(), "地效阻力混合/符号兜底错误")
	failed += _check("indoor_ceiling", _indoor_ceiling(), "室内天花板未挡住飞机")
	failed += _check("indoor_side_wall", _indoor_side_wall(), "室内侧墙未反弹")
	failed += _check("indoor_end_wall", _indoor_end_wall(), "室内端墙未停机")
	failed += _check("weather_labels", _weather_labels(), "天气名称重复或缺失")
	failed += _check("weather_hints", _weather_hints(), "天气提示缺失")
	failed += _check("weather_aero_mods", _weather_aero_mods(), "天气气动修正错误")
	failed += _check("weather_mean_wind", _weather_mean_wind(), "平均风错误")
	failed += _check("weather_sample_wind", _weather_sample_wind(), "瞬时风场错误")
	failed += _check("weather_sky_presets", _weather_sky_presets(), "天空预设字段不完整")
	failed += _check("speed_from_power_range", _speed_from_power_range(), "蓄力速度未夹紧/不单调")
	failed += _check("alpha_from_throw_range", _alpha_from_throw_range(), "出手迎角映射错误")
	failed += _check("bank_from_yaw_range", _bank_from_yaw_range(), "侧倾映射错误")
	failed += _check("omega_from_throw_range", _omega_from_throw_range(), "出手角速度错误")
	failed += _check("thrower_geometry", _thrower_geometry(), "手位/瞄准基座错误")
	failed += _check("aim_pose_degenerate", _aim_pose_degenerate(), "垂直瞄准时机位未兜底")
	failed += _check("aim_pose_zoom_clamp", _aim_pose_zoom_clamp(), "瞄准机位缩放未夹紧")
	failed += _check("shot_params_continuous", _shot_params_continuous(), "切镜参数不连续")
	failed += _check("shot_params_landed", _shot_params_landed(), "落地定格镜头错误")
	failed += _check("shot_slow_pullback", _shot_slow_pullback(), "慢速滑翔未拉远")
	failed += _check("fold_ids_unique", _fold_ids_unique(), "折法 id 重复或为空")
	failed += _check("fold_find_missing", _fold_find_missing(), "找不到的 id 应返回空字典")
	failed += _check("fold_geometry_sane", _fold_geometry_sane(), "折法尺寸/质量不合理")
	print("UnitChecks failed=%d" % failed)
	if failed == 0:
		print("UnitChecks PASS")
	return failed


static func _check(name: String, ok: bool, detail: String) -> int:
	if ok:
		print("  PASS  %s" % name)
		return 0
	print("  FAIL  %s  %s" % [name, detail])
	return 1


static func _near(a: float, b: float, eps := 1e-5) -> bool:
	return absf(a - b) <= eps


# ---------------- AeroMath ----------------

static func _aspect_ratio_edges() -> bool:
	if not _near(AeroMath.aspect_ratio(0.30, 0.045), 2.0, 1e-6):
		return false
	# 面积退化时不能除零
	return _near(AeroMath.aspect_ratio(0.3, 0.0), 1.0) and _near(AeroMath.aspect_ratio(0.3, -1.0), 1.0)


static func _helmbold_cla_curve() -> bool:
	var lo := AeroMath.helmbold_cla(0.8)
	var mid := AeroMath.helmbold_cla(2.0)
	var hi := AeroMath.helmbold_cla(8.0)
	if not (lo < mid and mid < hi and hi < TAU):
		return false
	# AR=2 时正好是 2π 的一半
	return _near(mid, TAU * 0.5, 1e-6)


static func _induced_drag_k_clamps() -> bool:
	var k_lo_ar := AeroMath.induced_drag_k(1.0, 0.65)
	var k_hi_ar := AeroMath.induced_drag_k(6.0, 0.65)
	if not (k_hi_ar < k_lo_ar):
		return false
	# e 与 AR 都有下限，禁止爆到无穷
	var k_zero := AeroMath.induced_drag_k(0.0, 0.0)
	if not _near(k_zero, 1.0 / (PI * 0.2 * 0.12), 1e-6):
		return false
	return AeroMath.induced_drag_k(-3.0, -1.0) == k_zero


static func _ground_effect_curve() -> bool:
	var span := 0.24
	if not _near(AeroMath.ground_effect(0.0, span), 0.45, 1e-6):
		return false
	if not _near(AeroMath.ground_effect(span * 1.2, span), 1.0, 1e-6):
		return false
	if not _near(AeroMath.ground_effect(span * 4.0, span), 1.0, 1e-6):
		return false
	var a := AeroMath.ground_effect(span * 0.2, span)
	var b := AeroMath.ground_effect(span * 0.8, span)
	if not (a < b and b < 1.0):
		return false
	# 展长退化时不该改阻力
	return _near(AeroMath.ground_effect(0.5, 0.0), 1.0)


static func _pitch_cm_damping() -> bool:
	var p := {"cm0": 0.03, "cma_per_rad": -0.3, "cmq": -8.0, "alpha_stall_deg": 12.0}
	var mac := 0.08
	var still := AeroMath.pitch_cm(0.0, 0.0, 8.0, p, mac)
	if not _near(still, 0.03, 1e-6):
		return false
	# 抬头角速度必须被阻尼成低头力矩
	var damped := AeroMath.pitch_cm(0.0, 1.5, 8.0, p, mac)
	if not (damped < still):
		return false
	# 迎角越大越低头，且失速后额外低头
	var pre := AeroMath.pitch_cm(deg_to_rad(10.0), 0.0, 8.0, p, mac)
	var post := AeroMath.pitch_cm(deg_to_rad(20.0), 0.0, 8.0, p, mac)
	if not (post < pre and pre < still):
		return false
	# 低动压时风标力矩放大，保证纸飞机仍能对风
	var slow := AeroMath.pitch_cm(deg_to_rad(20.0), 0.0, 0.8, p, mac)
	return absf(slow) > absf(post)


static func _aero_angles_signs() -> bool:
	# 气流从下方来（v_body.y<0）＝正迎角
	var up := AeroMath.aero_angles(Vector3(10.0, -1.0, 0.0))
	if not (up.x > 0.0 and _near(up.y, 0.0, 1e-6)):
		return false
	var down := AeroMath.aero_angles(Vector3(10.0, 1.0, 0.0))
	if not (down.x < 0.0 and _near(down.x, -up.x, 1e-6)):
		return false
	# +Z 速度分量＝正侧滑
	var slip := AeroMath.aero_angles(Vector3(10.0, 0.0, 2.0))
	if not (slip.y > 0.0 and _near(slip.y, atan2(2.0, 10.0), 1e-6)):
		return false
	# 纯垂直下坠不该除零
	var plunge := AeroMath.aero_angles(Vector3(0.0, -5.0, 0.0))
	return _near(plunge.x, PI * 0.5, 1e-5) and _near(plunge.y, 0.0, 1e-6)


static func _ld_ratio_guard() -> bool:
	if not _near(AeroMath.ld_ratio(0.8, 0.0), 0.0):
		return false
	return _near(AeroMath.ld_ratio(0.9, 0.09), 10.0, 1e-6)


static func _inertia_scales_with_mass() -> bool:
	var a := AeroMath.inertia_diag(0.005, 0.26, 0.20)
	var b := AeroMath.inertia_diag(0.010, 0.26, 0.20)
	if not (_near(b.x / a.x, 2.0, 1e-4) and _near(b.z / a.z, 2.0, 1e-4)):
		return false
	# 偏航惯量＝滚转+俯仰
	if not _near(a.y, a.x + a.z, 1e-9):
		return false
	# 质量趋零时仍有数值下限
	var tiny := AeroMath.inertia_diag(0.0, 0.0, 0.0)
	return tiny.x > 0.0 and tiny.y > 0.0 and tiny.z > 0.0


# ---------------- FlightState ----------------

static func _flight_state_distance() -> bool:
	var st := FlightState.new()
	st.origin = Vector3(1.0, 1.55, -2.0)
	st.pos = Vector3(4.0, 12.0, 2.0)
	return _near(st.ground_distance(), 5.0, 1e-5)


static func _flight_state_clone() -> bool:
	var src := FlightState.new()
	src.pos = Vector3(3, 4, 5)
	src.vel = Vector3(6, 7, 8)
	src.basis = Basis.IDENTITY.rotated(Vector3.UP, 0.4)
	src.omega = Vector3(0.1, 0.2, 0.3)
	src.time = 2.5
	src.path_length = 9.5
	src.max_alt = 4.25
	src.max_speed = 11.5
	src.flying = true
	src.landed = true
	src.origin = Vector3(1, 1.55, 1)
	src.last_alpha = 0.11
	src.last_beta = 0.12
	src.last_cl = 0.85
	src.last_cd = 0.09
	src.last_ld = 9.4
	src.last_q = 24.0
	src.last_airspeed = 6.25
	var dst := FlightState.new()
	dst.clone_from(src)
	var same := dst.pos == src.pos and dst.vel == src.vel and dst.basis == src.basis \
		and dst.omega == src.omega and dst.time == src.time and dst.path_length == src.path_length \
		and dst.max_alt == src.max_alt and dst.max_speed == src.max_speed \
		and dst.flying == src.flying and dst.landed == src.landed and dst.origin == src.origin \
		and dst.last_alpha == src.last_alpha and dst.last_beta == src.last_beta \
		and dst.last_cl == src.last_cl and dst.last_cd == src.last_cd \
		and dst.last_ld == src.last_ld and dst.last_q == src.last_q \
		and dst.last_airspeed == src.last_airspeed
	if not same:
		return false
	# 拷贝后互不影响
	src.pos = Vector3.ZERO
	src.flying = false
	return dst.pos == Vector3(3, 4, 5) and dst.flying


# ---------------- FlightIntegrator ----------------

static func _plane(id: String) -> Dictionary:
	return FoldLibrary.find_id(FoldLibrary.load_all(), id)


static func _integrator_noop() -> bool:
	var integ := FlightIntegrator.new()
	var plane := _plane("suzanne")
	var st := FlightState.new()
	st.pos = Vector3(0, 5, 0)
	st.origin = st.pos
	st.vel = Vector3(6, 0, 0)
	st.flying = false
	integ.step(st, plane, Vector3.ZERO, 1.0 / 120.0)
	if st.pos != Vector3(0, 5, 0) or st.time != 0.0:
		return false
	st.flying = true
	integ.step(st, plane, Vector3.ZERO, 0.0)
	if st.pos != Vector3(0, 5, 0) or st.time != 0.0:
		return false
	integ.step(st, plane, Vector3.ZERO, -0.5)
	return st.pos == Vector3(0, 5, 0) and st.time == 0.0


static func _integrator_helpers() -> bool:
	var integ := FlightIntegrator.new()
	if not _near(integ.cd0_keep(0.1, 1.0), 0.1, 1e-6):
		return false
	if not _near(integ.cd0_keep(0.1, 0.0), 0.072, 1e-6):
		return false
	# 贴地时阻力必须比高空小
	if not (integ.cd0_keep(0.1, 0.45) < integ.cd0_keep(0.1, 1.0)):
		return false
	if not _near(integ.sign_or(0.0, 1.0), 1.0):
		return false
	if not _near(integ.sign_or(0.0, -1.0), -1.0):
		return false
	return _near(integ.sign_or(-2.0, 1.0), -1.0) and _near(integ.sign_or(2.0, -1.0), 1.0)


static func _indoor_state(pos: Vector3, vel: Vector3) -> FlightState:
	var st := FlightState.new()
	st.pos = pos
	st.origin = Vector3(0, 1.55, 0)
	st.vel = vel
	st.flying = true
	return st


static func _indoor_spec() -> Dictionary:
	return {"y_max": 10.0, "z_max": 7.2, "x_max": 77.8, "x_min": -3.6}


static func _indoor_ceiling() -> bool:
	var integ := FlightIntegrator.new()
	var st := _indoor_state(Vector3(10.0, 11.5, 0.0), Vector3(6.0, 3.0, 0.0))
	integ._collide_bounds(st, _indoor_spec())
	return _near(st.pos.y, 10.0, 1e-4) and st.vel.y <= 0.0 and st.flying


static func _indoor_side_wall() -> bool:
	var integ := FlightIntegrator.new()
	var st := _indoor_state(Vector3(10.0, 3.0, 8.4), Vector3(6.0, 0.0, 2.0))
	integ._collide_bounds(st, _indoor_spec())
	if not (_near(st.pos.z, 7.2, 1e-4) and st.vel.z < 0.0):
		return false
	var mirrored := _indoor_state(Vector3(10.0, 3.0, -8.4), Vector3(6.0, 0.0, -2.0))
	integ._collide_bounds(mirrored, _indoor_spec())
	return _near(mirrored.pos.z, -7.2, 1e-4) and mirrored.vel.z > 0.0


static func _indoor_end_wall() -> bool:
	var integ := FlightIntegrator.new()
	var slow := _indoor_state(Vector3(80.0, 3.0, 0.0), Vector3(2.0, 0.0, 0.0))
	integ._collide_bounds(slow, _indoor_spec())
	if not (_near(slow.pos.x, 77.8, 1e-4) and slow.landed and not slow.flying and slow.vel == Vector3.ZERO):
		return false
	# 撞墙够快时只反弹不停机
	var fast := _indoor_state(Vector3(80.0, 3.0, 0.0), Vector3(30.0, 0.0, 0.0))
	integ._collide_bounds(fast, _indoor_spec())
	if not (fast.flying and fast.vel.x <= 0.0):
		return false
	# 起飞线后方也有墙
	var behind := _indoor_state(Vector3(-5.0, 3.0, 0.0), Vector3(-2.0, 0.0, 0.0))
	integ._collide_bounds(behind, _indoor_spec())
	return _near(behind.pos.x, -3.6, 1e-4) and behind.vel.x >= 0.0


# ---------------- WeatherKit ----------------

static func _kinds() -> Array[int]:
	var out: Array[int] = []
	for i in _WX.count():
		out.append(i)
	return out


static func _weather_labels() -> bool:
	if _WX.count() != _WX.Kind.size():
		return false
	var seen := {}
	for k in _kinds():
		var s := _WX.label(k)
		if s.is_empty() or seen.has(s):
			return false
		seen[s] = true
	# 越界回落到晴朗
	return _WX.label(-1) == _WX.label(_WX.Kind.CLEAR) and _WX.label(99) == _WX.label(_WX.Kind.CLEAR)


static func _weather_hints() -> bool:
	for k in _kinds():
		if _WX.hint(k, false).is_empty():
			return false
		if _WX.hint(k, true) != _WX.hint(_WX.Kind.CLEAR, true):
			return false
	return not _WX.hint(_WX.Kind.GUSTY, true).is_empty()


static func _weather_aero_mods() -> bool:
	var neutral := {"rho": 1.0, "mass": 1.0, "cd": 1.0, "cl": 1.0, "thermal": 0.0}
	for k in _kinds():
		var indoor: Dictionary = _WX.aero(k, true)
		if indoor != neutral:
			return false
		var out: Dictionary = _WX.aero(k, false)
		for key in neutral.keys():
			if not out.has(key):
				return false
	var rain: Dictionary = _WX.aero(_WX.Kind.RAIN, false)
	if not (float(rain["mass"]) > 1.0 and float(rain["cd"]) > 1.0 and float(rain["cl"]) < 1.0):
		return false
	var thermal: Dictionary = _WX.aero(_WX.Kind.THERMAL, false)
	if not (float(thermal["thermal"]) > 0.0 and float(thermal["rho"]) < 1.0):
		return false
	var clear: Dictionary = _WX.aero(_WX.Kind.CLEAR, false)
	return clear == neutral


static func _weather_mean_wind() -> bool:
	for k in _kinds():
		if _WX.mean_wind(k, true) != Vector3.ZERO:
			return false
		var w := _WX.mean_wind(k, false)
		# 平均风不含垂直分量，也不该超过纸飞机能顶住的量级
		if not (_near(w.y, 0.0) and w.length() < 3.0):
			return false
	var cross := _WX.mean_wind(_WX.Kind.CROSSWIND, false)
	if not (cross.z > 1.0):
		return false
	var breeze := _WX.mean_wind(_WX.Kind.BREEZE, false)
	var clear := _WX.mean_wind(_WX.Kind.CLEAR, false)
	return breeze.x > clear.x and _near(clear.z, 0.0)


static func _weather_sample_wind() -> bool:
	for k in _kinds():
		if _WX.sample_wind(k, true, Vector3(12, 3, 1), 2.0) != Vector3.ZERO:
			return false
	# 晴朗＝定常风
	if _WX.sample_wind(_WX.Kind.CLEAR, false, Vector3(5, 2, 0), 3.0) != _WX.mean_wind(_WX.Kind.CLEAR, false):
		return false
	# 阵风随时间抖动
	var g0 := _WX.sample_wind(_WX.Kind.GUSTY, false, Vector3(5, 2, 0), 0.0)
	var g1 := _WX.sample_wind(_WX.Kind.GUSTY, false, Vector3(5, 2, 0), 1.1)
	if g0.distance_to(g1) < 0.2:
		return false
	# 热气流：低空有上升分量，9 m 以上归零
	var lifted := 0
	for i in 24:
		var t := float(i) * 0.37
		if _WX.sample_wind(_WX.Kind.THERMAL, false, Vector3(6, 1.0, 3), t).y > 0.0:
			lifted += 1
		if _WX.sample_wind(_WX.Kind.THERMAL, false, Vector3(6, 12.0, 3), t).y != 0.0:
			return false
	if lifted == 0:
		return false
	# 降雨带下沉分量
	return _WX.sample_wind(_WX.Kind.RAIN, false, Vector3(4, 2, 0), 0.5).y < 0.0


static func _weather_sky_presets() -> bool:
	var keys := ["top", "horizon", "ground", "fog", "fog_d", "sun", "sun_e", "sat"]
	for k in _kinds():
		var sky: Dictionary = _WX.sky(k)
		for key in keys:
			if not sky.has(key):
				print("    sky %d missing %s" % [k, key])
				return false
		if float(sky["fog_d"]) <= 0.0 or float(sky["sun_e"]) <= 0.0:
			return false
	# 雨天最暗、最浓雾
	var rain: Dictionary = _WX.sky(_WX.Kind.RAIN)
	var clear: Dictionary = _WX.sky(_WX.Kind.CLEAR)
	return float(rain["fog_d"]) > float(clear["fog_d"]) and float(rain["sun_e"]) < float(clear["sun_e"])


# ---------------- ThrowController ----------------

static func _speed_from_power_range() -> bool:
	var rec := 6.5
	var prev := -1.0
	for i in 21:
		var pw := float(i) / 20.0
		var v := ThrowController.speed_from_power(rec, pw, false)
		if v < ThrowController.SPEED_MIN - 1e-6 or v > ThrowController.SPEED_MAX + 1e-6:
			return false
		if v < prev - 1e-6:
			return false
		prev = v
	# 越界力度按 0/1 处理
	if not _near(ThrowController.speed_from_power(rec, -3.0, false), ThrowController.speed_from_power(rec, 0.0, false), 1e-6):
		return false
	if not _near(ThrowController.speed_from_power(rec, 9.0, false), ThrowController.speed_from_power(rec, 1.0, false), 1e-6):
		return false
	# 室内比赛用力上限更高，轻点则一致
	if not (ThrowController.speed_from_power(rec, 1.0, true) > ThrowController.speed_from_power(rec, 1.0, false)):
		return false
	if not _near(ThrowController.speed_from_power(rec, 0.0, true), ThrowController.speed_from_power(rec, 0.0, false), 1e-6):
		return false
	# 慢机也不会低于最低出手速度
	return _near(ThrowController.speed_from_power(1.0, 0.0, false), ThrowController.SPEED_MIN, 1e-6)


static func _alpha_from_throw_range() -> bool:
	for pitch in [-4.0, 0.0, 8.0, 28.0, 90.0]:
		for i in 11:
			var a := ThrowController.alpha_from_throw(pitch, float(i) / 10.0)
			if a < -1.5 - 1e-6 or a > 16.0 + 1e-6:
				return false
	# 抬头越多迎角越大，力度越大迎角越小
	var lofted := ThrowController.alpha_from_throw(22.0, 0.2)
	var flat := ThrowController.alpha_from_throw(3.0, 0.2)
	var hard := ThrowController.alpha_from_throw(22.0, 1.0)
	return lofted > flat and hard < lofted


static func _bank_from_yaw_range() -> bool:
	if not _near(ThrowController.bank_from_yaw(-90.0), 0.0, 1e-6):
		return false
	# 向左瞄（yaw 更大）＝向左压坡度
	var left := ThrowController.bank_from_yaw(-70.0)
	var right := ThrowController.bank_from_yaw(-110.0)
	if not (left < 0.0 and right > 0.0 and _near(left, -right, 1e-6)):
		return false
	# 极端 yaw 被夹在 ±18°
	return _near(ThrowController.bank_from_yaw(360.0), -18.0, 1e-6) and _near(ThrowController.bank_from_yaw(-360.0), 18.0, 1e-6)


static func _omega_from_throw_range() -> bool:
	var flat := ThrowController.omega_from_throw(8.0, 0.35, 0.0)
	if not (_near(flat.y, 0.0) and absf(flat.z) < 0.2):
		return false
	# 力度越大抬头角速度越大，且被夹在 2.8 以内
	var soft := ThrowController.omega_from_throw(8.0, 0.1, 0.0)
	var hard := ThrowController.omega_from_throw(8.0, 1.0, 0.0)
	if not (hard.z > soft.z and hard.z <= 2.8 + 1e-6 and soft.z >= -0.4 - 1e-6):
		return false
	if ThrowController.omega_from_throw(90.0, 1.0, 0.0).z > 2.8 + 1e-6:
		return false
	# 坡度带来同号滚转角速度
	var banked := ThrowController.omega_from_throw(8.0, 0.5, 12.0)
	return banked.x > 0.0 and ThrowController.omega_from_throw(8.0, 0.5, -12.0).x < 0.0


static func _thrower_geometry() -> bool:
	var t := ThrowController.new()
	t.yaw = -90.0
	t.pitch = 8.0
	t.power = 0.4
	var ok := _near(t.hand_position().y, ThrowController.HAND_HEIGHT, 1e-6)
	# 看点在手前方（+X）
	var look := t.look_target()
	ok = ok and look.x > t.hand_position().x + 0.5
	ok = ok and t.aim_basis().is_equal_approx(AeroMath.aim_basis(-90.0, 8.0))
	ok = ok and _near(t.launch_alpha_deg(), ThrowController.alpha_from_throw(8.0, 0.4), 1e-6)
	ok = ok and _near(t.launch_bank_deg(), ThrowController.bank_from_yaw(-90.0), 1e-6)
	ok = ok and t.launch_omega().is_equal_approx(ThrowController.omega_from_throw(8.0, 0.4, t.launch_bank_deg()))
	# 仰角上下限覆盖推荐出手
	ok = ok and ThrowController.PITCH_MIN < 8.0 and ThrowController.PITCH_MAX > 8.0
	t.free()
	return ok


# ---------------- ChaseCamera ----------------

static func _aim_pose_degenerate() -> bool:
	var hand := Vector3(0.15, 1.55, 0.0)
	# 垂直向上瞄时水平投影退化，必须回落到 +X
	var pose := ChaseCamera.aim_pose(hand, Vector3.UP, 1.0)
	var pos: Vector3 = pose["pos"]
	var look: Vector3 = pose["look"]
	return pos.x < hand.x and look.x > hand.x and pos.y >= 1.35 - 1e-6 and look.y >= 0.25 - 1e-6


static func _aim_pose_zoom_clamp() -> bool:
	var hand := Vector3(0.15, 1.55, 0.0)
	var fwd := Vector3.RIGHT
	var wide: Vector3 = ChaseCamera.aim_pose(hand, fwd, 99.0)["pos"]
	var capped: Vector3 = ChaseCamera.aim_pose(hand, fwd, 2.2)["pos"]
	if not wide.is_equal_approx(capped):
		return false
	var tight: Vector3 = ChaseCamera.aim_pose(hand, fwd, -5.0)["pos"]
	var floor_pos: Vector3 = ChaseCamera.aim_pose(hand, fwd, 0.55)["pos"]
	if not tight.is_equal_approx(floor_pos):
		return false
	# 拉远时机位离手更远，且始终不低于 1.35 m
	return capped.distance_to(hand) > tight.distance_to(hand) and tight.y >= 1.35 - 1e-6


static func _shot_params_continuous() -> bool:
	var cam := ChaseCamera.new()
	var keys := ["back", "side", "height", "lead", "look_up", "fov", "pos_lag", "look_lag"]
	var ok := true
	for t in [0.0, 0.7, 0.75, 0.8, 2.35, 2.4, 2.45, 4.15, 4.2, 4.25, 7.0, 30.0]:
		var s: Dictionary = cam._shot_params(t, false, 6.5)
		for k in keys:
			if not s.has(k):
				ok = false
		if float(s["back"]) <= 0.0 or float(s["fov"]) < 38.0 or float(s["fov"]) > 52.0:
			ok = false
		if float(s["pos_lag"]) <= 0.0 or float(s["look_lag"]) <= 0.0:
			ok = false
	# 切镜边界左右必须连续（不跳镜）
	for edge in [0.75, 2.4, 4.2]:
		var a: Dictionary = cam._shot_params(edge - 0.002, false, 6.5)
		var b: Dictionary = cam._shot_params(edge + 0.002, false, 6.5)
		for k in keys:
			if absf(float(a[k]) - float(b[k])) > 0.05:
				print("    shot jump at t=%.2f %s: %.3f -> %.3f" % [edge, k, float(a[k]), float(b[k])])
				ok = false
	# 6.6 s 之后镜头稳定
	var late_a: Dictionary = cam._shot_params(6.6, false, 6.5)
	var late_b: Dictionary = cam._shot_params(30.0, false, 6.5)
	for k in keys:
		if not _near(float(late_a[k]), float(late_b[k]), 1e-4):
			ok = false
	cam.free()
	return ok


static func _shot_params_landed() -> bool:
	var cam := ChaseCamera.new()
	var a: Dictionary = cam._shot_params(0.1, true, 6.0)
	var b: Dictionary = cam._shot_params(9.0, true, 0.0)
	var ok := true
	for k in a.keys():
		if not _near(float(a[k]), float(b[k]), 1e-6):
			ok = false
	# 定格镜头在侧后上方，慢慢推
	ok = ok and float(a["back"]) > 2.0 and float(a["height"]) > 1.0 and float(a["pos_lag"]) < 5.0
	cam.free()
	return ok


static func _shot_slow_pullback() -> bool:
	var cam := ChaseCamera.new()
	var slow := float(cam._shot_params(3.0, false, 1.0)["back"])
	var fast := float(cam._shot_params(3.0, false, 9.0)["back"])
	cam.free()
	return slow > fast and slow - fast < 0.6


# ---------------- FoldLibrary ----------------

static func _fold_ids_unique() -> bool:
	var planes := FoldLibrary.load_all()
	var seen := {}
	for p in planes:
		var id := str(p.get("id", ""))
		if id.is_empty() or seen.has(id):
			print("    duplicate/empty id: '%s'" % id)
			return false
		seen[id] = true
		if FoldLibrary.find_id(planes, id) != p:
			return false
	return planes.size() >= 15


static func _fold_find_missing() -> bool:
	var planes := FoldLibrary.load_all()
	return FoldLibrary.find_id(planes, "no_such_fold").is_empty() and FoldLibrary.find_id(planes, "").is_empty()


static func _fold_geometry_sane() -> bool:
	for p in FoldLibrary.load_all():
		var id := str(p.get("id", "?"))
		var span := float(p.get("span_m", 0.0))
		var length := float(p.get("length_m", 0.0))
		var area := float(p.get("area_m2", 0.0))
		var mass := float(p.get("mass_g", 0.0))
		# 纸折件的物理尺度：展长/机长 2~60 cm，纸重 0.5~30 g（含纸条类特种折法）
		if span < 0.02 or span > 0.6 or length < 0.02 or length > 0.6:
			print("    %s size span=%.3f len=%.3f" % [id, span, length])
			return false
		if area <= 0.0 or area > span * length:
			print("    %s area=%.4f" % [id, area])
			return false
		if mass < 0.5 or mass > 30.0:
			print("    %s mass=%.2f g" % [id, mass])
			return false
		if AeroMath.aspect_ratio(span, area) > 12.0:
			print("    %s ar=%.2f" % [id, AeroMath.aspect_ratio(span, area)])
			return false
		var rec: Dictionary = p.get("throw", {})
		if rec.is_empty():
			print("    %s missing throw" % id)
			return false
		var speed := float(rec.get("speed_ms", 0.0))
		var pitch := float(rec.get("pitch_deg", 999.0))
		if speed < ThrowController.SPEED_MIN or speed > ThrowController.SPEED_MAX:
			print("    %s throw speed=%.2f" % [id, speed])
			return false
		if pitch < ThrowController.PITCH_MIN or pitch > ThrowController.PITCH_MAX:
			print("    %s throw pitch=%.2f" % [id, pitch])
			return false
	return true
