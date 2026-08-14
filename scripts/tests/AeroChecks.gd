class_name AeroChecks
extends Object
## 可失败的气动/图鉴检查，供无头脚本与 Main --self-test 共用。

const _WX := preload("res://scripts/world/WeatherKit.gd")


static var planes: Array[Dictionary] = []


static func run() -> int:
	planes = FoldLibrary.load_all()
	var failed := 0
	failed += _check("catalog_min_15", planes.size() >= 15, "折法数量=%d" % planes.size())
	failed += _check("has_suzanne", not FoldLibrary.find_id(planes, "suzanne").is_empty(), "缺少 suzanne")
	failed += _check("has_web_fields", _catalog_fields(), "图鉴字段不完整")
	failed += _check("angles_level", _angles_level(), "平飞迎角不为 0")
	failed += _check("cl_increases", _cl_slope(), "升力线斜率异常")
	failed += _check("stall_drop", _stall_behavior(), "失速后 CL 未下降")
	failed += _check("stall_onset", _stall_onset(), "刚过失速 CL 应低于失速前")
	failed += _check("glider_more_lift", _glider_vs_dart_lift(), "滑翔机升力应大于飞镖")
	failed += _check("suzanne_better_ld", _suzanne_ld(), "苏珊升阻比应优于飞镖")
	failed += _check("falls_when_still", _falls(), "静止时应下落")
	failed += _check("wind_changes_track", _wind_effect(), "风未改变轨迹")
	failed += _check("distance_meters", _distance_positive(), "水平距离应为正米制")
	failed += _check("dart_faster", _dart_faster(), "飞镖最大空速应高于宽翼滑翔")
	failed += _check("sail_or_suzanne_far", _distance_order(), "纪录/滑翔机应不短于圆筒机")
	failed += _check("glider_glides", _glider_glides(), "宽翼与长翼都应明显滑翔")
	failed += _check("throw_pitch_up", _throw_pitch_up(), "正仰角必须向上且朝 +X")
	failed += _check("game_throw_matches_sim", _game_throw_matches_sim(), "游戏出手应接近自测距离")
	failed += _check("inertia_axes", _inertia_axes(), "俯仰惯量应小于偏航惯量")
	failed += _check("sideslip_restoring", _sideslip_restoring(), "正侧滑应产生 -Z 恢复力")
	failed += _check("lands_and_stops", _lands_and_stops(), "落地后应停止")
	failed += _check("sidewind_survive", _sidewind_survive(), "6cm/s 侧风不得把苏珊打翻")
	failed += _check("default_wind_ok", _default_wind_ok(), "默认风下手投苏珊应能滑出去")
	failed += _check("aim_camera_sees_ground", _aim_camera_sees_ground(), "瞄准镜头必须朝下看到跑道")
	failed += _check("suzanne_long_glide", _suzanne_long_glide(), "苏珊推荐投必须出现长滑翔")
	failed += _check("throw_power_spreads", _throw_power_spreads(), "力度必须改出不同航迹")
	failed += _check("throw_pitch_spreads", _throw_pitch_spreads(), "仰角必须改出不同高度")
	failed += _check("throw_yaw_drifts", _throw_yaw_drifts(), "侧向出手必须带侧向速度")
	failed += _check("weather_rain_sinks", _weather_rain_sinks(), "雨天应比晴天沉")
	failed += _check("weather_cross_drifts", _weather_cross_drifts(), "侧风应吹偏轨迹")
	failed += _check("indoor_still_air", _indoor_still_air(), "室内必须静风")
	failed += _check("replay_can_pause", _replay_can_pause(), "回放必须能暂停并保持姿态")
	print("AeroSelfTest failed=%d" % failed)
	if failed == 0:
		print("AeroSelfTest PASS  planes=%d" % planes.size())
		_print_sample_flights()
	return failed


static func _print_sample_flights() -> void:
	for id in ["classic_dart", "suzanne", "wide_glider", "sailplane", "tube", "harrier"]:
		var p := FoldLibrary.find_id(planes, id)
		if p.is_empty():
			continue
		var rec: Dictionary = p.get("throw", {})
		var st := _sim(id, float(rec.get("speed_ms", 12.0)), float(rec.get("pitch_deg", 8.0)), Vector3.ZERO, 18.0)
		print("  FLIGHT  %s  dist=%.2fm  path=%.2fm  t=%.2fs  maxH=%.2fm  land=%s" % [
			id, st.ground_distance(), st.path_length, st.time, st.max_alt, str(st.landed)
		])


static func _check(name: String, ok: bool, detail: String) -> int:
	if ok:
		print("  PASS  %s" % name)
		return 0
	print("  FAIL  %s  %s" % [name, detail])
	return 1


static func _catalog_fields() -> bool:
	for p in planes:
		for k in ["id", "name_zh", "span_m", "length_m", "area_m2", "mass_g", "aero", "fold_steps"]:
			if not p.has(k):
				print("    missing %s in %s" % [k, p.get("id", "?")])
				return false
		if (p["aero"] as Dictionary).is_empty():
			return false
	return true


static func _angles_level() -> bool:
	var ab := AeroMath.aero_angles(Vector3(10, 0, 0))
	return absf(ab.x) < 1e-4 and absf(ab.y) < 1e-4


static func _cl_slope() -> bool:
	var p := {"cl0": 0.0, "cla_per_rad": 2.5, "cl_max": 1.0, "alpha_stall_deg": 14.0}
	var a := AeroMath.lift_coefficient(deg_to_rad(4.0), p)
	var b := AeroMath.lift_coefficient(deg_to_rad(8.0), p)
	return b > a and a > 0.1


static func _stall_behavior() -> bool:
	var p := {"cl0": 0.05, "cla_per_rad": 2.5, "cl_max": 0.8, "alpha_stall_deg": 12.0}
	var mid := AeroMath.lift_coefficient(deg_to_rad(10.0), p)
	var deep := AeroMath.lift_coefficient(deg_to_rad(50.0), p)
	return mid > 0.4 and absf(deep) < mid


static func _stall_onset() -> bool:
	var p := {"cl0": 0.05, "cla_per_rad": 2.5, "cl_max": 0.8, "alpha_stall_deg": 12.0}
	var at := AeroMath.lift_coefficient(deg_to_rad(12.0), p)
	var just := AeroMath.lift_coefficient(deg_to_rad(12.3), p)
	var hi := AeroMath.lift_coefficient(deg_to_rad(25.0), p)
	# 禁止刚过失速跳到 cl_max；25° 必须低于失速点
	return just <= at + 0.03 and absf(just - at) < 0.08 and hi < at


static func _glider_vs_dart_lift() -> bool:
	var dart := FoldLibrary.find_id(planes, "classic_dart")
	var glider := FoldLibrary.find_id(planes, "wide_glider")
	if dart.is_empty() or glider.is_empty():
		return false
	var v := 8.0
	var q := 0.5 * AeroMath.RHO_SL * v * v
	var a := deg_to_rad(6.0)
	var l_d := q * float(dart["area_m2"]) * AeroMath.lift_coefficient(a, dart["aero"] as Dictionary)
	var l_g := q * float(glider["area_m2"]) * AeroMath.lift_coefficient(a, glider["aero"] as Dictionary)
	return l_g > l_d


static func _suzanne_ld() -> bool:
	var dart := FoldLibrary.find_id(planes, "classic_dart")
	var suz := FoldLibrary.find_id(planes, "suzanne")
	var a := deg_to_rad(6.0)
	var ar_d := AeroMath.aspect_ratio(float(dart["span_m"]), float(dart["area_m2"]))
	var ar_s := AeroMath.aspect_ratio(float(suz["span_m"]), float(suz["area_m2"]))
	var cl_d := AeroMath.lift_coefficient(a, dart["aero"] as Dictionary)
	var cl_s := AeroMath.lift_coefficient(a, suz["aero"] as Dictionary)
	var cd_d := AeroMath.drag_coefficient(a, cl_d, dart["aero"] as Dictionary, ar_d)
	var cd_s := AeroMath.drag_coefficient(a, cl_s, suz["aero"] as Dictionary, ar_s)
	return AeroMath.ld_ratio(cl_s, cd_s) > AeroMath.ld_ratio(cl_d, cd_d)


static func _sim(id: String, speed: float, pitch_deg: float, wind: Vector3, seconds: float, wx: Dictionary = {}, alpha_deg: float = -1.0) -> FlightState:
	var plane: Dictionary = FoldLibrary.find_id(planes, id).duplicate(true)
	for k in wx.keys():
		plane[k] = wx[k]
	var integ := FlightIntegrator.new()
	var st := FlightState.new()
	var pitch := deg_to_rad(pitch_deg)
	var vel := Vector3(cos(pitch) * speed, sin(pitch) * speed, 0.0)
	st.pos = Vector3(0, 1.55, 0)
	st.origin = st.pos
	st.vel = vel
	var x := vel.normalized() if vel.length() > 0.05 else Vector3.RIGHT
	var z := x.cross(Vector3.UP)
	if z.length() < 0.05:
		z = Vector3.FORWARD
	z = z.normalized()
	var y := z.cross(x).normalized()
	var a := ThrowController.LAUNCH_ALPHA_DEG if alpha_deg < 0.0 else alpha_deg
	st.basis = Basis(x, y, z).rotated(z, deg_to_rad(a)).orthonormalized()
	st.flying = true
	var t := 0.0
	var dt := 1.0 / 120.0
	while t < seconds and st.flying:
		integ.step(st, plane, wind, dt)
		t += dt
	return st


static func _falls() -> bool:
	var st := _sim("classic_dart", 0.0, 0.0, Vector3.ZERO, 1.2)
	return st.pos.y < 1.4 or st.landed


static func _wind_effect() -> bool:
	var a := _sim("wide_glider", 5.2, 9.0, Vector3.ZERO, 2.5)
	var b := _sim("wide_glider", 5.2, 9.0, Vector3(0, 0, 3.5), 2.5)
	return absf(a.pos.z - b.pos.z) > 0.4


static func _distance_positive() -> bool:
	var st := _sim("suzanne", 6.5, 8.0, Vector3.ZERO, 16.0)
	return st.ground_distance() > 12.0 and st.path_length >= st.ground_distance() * 0.9


static func _dart_faster() -> bool:
	var d := _sim("classic_dart", 6.4, 12.0, Vector3.ZERO, 2.0)
	var g := _sim("wide_glider", 5.2, 9.0, Vector3.ZERO, 2.0)
	return d.max_speed > g.max_speed


static func _distance_order() -> bool:
	var suz := _sim("suzanne", 6.5, 8.0, Vector3.ZERO, 16.0)
	var tube := _sim("tube", 4.6, 8.0, Vector3.ZERO, 10.0)
	return suz.ground_distance() > tube.ground_distance() * 2.5


static func _glider_glides() -> bool:
	var g := _sim("wide_glider", 5.2, 7.0, Vector3.ZERO, 16.0)
	var s := _sim("sailplane", 5.0, 7.0, Vector3.ZERO, 16.0)
	print("    glider=%.2f sail=%.2f t=%.2f/%.2f" % [g.ground_distance(), s.ground_distance(), g.time, s.time])
	return g.time > 6.0 and s.time > 8.0 and s.ground_distance() > 24.0 and g.ground_distance() > 16.0


static func _throw_pitch_up() -> bool:
	var b := AeroMath.aim_basis(-90.0, 12.0)
	var vel := -b.z
	var ang := rad_to_deg(atan2(vel.y, vel.x))
	return vel.y > 0.15 and vel.x > 0.85 and ang > 8.0 and ang < 16.0


static func _game_throw_matches_sim() -> bool:
	var rec: Dictionary = FoldLibrary.find_id(planes, "suzanne").get("throw", {})
	var speed := float(rec.get("speed_ms", 18.5))
	var pitch := float(rec.get("pitch_deg", 12.0))
	var sim := _sim("suzanne", speed, pitch, Vector3.ZERO, 16.0)
	var b := AeroMath.aim_basis(-90.0, pitch)
	var vel := -b.z * speed
	if absf(vel.z) < 0.002:
		vel.z = 0.0
	var elev := rad_to_deg(atan2(vel.y, vel.x))
	var game := _sim_vel("suzanne", vel, Vector3.ZERO, 16.0)
	print("    suz_sim=%.2f suz_game=%.2f elev=%.2f vel=%s sim_v=(%.2f,%.2f) t=%.2f/%.2f" % [
		sim.ground_distance(), game.ground_distance(), elev, str(vel),
		cos(deg_to_rad(pitch)) * speed, sin(deg_to_rad(pitch)) * speed,
		sim.time, game.time
	])
	return elev > 6.0 and game.ground_distance() > 18.0 and sim.ground_distance() > 18.0 and absf(sim.ground_distance() - game.ground_distance()) < 8.0


static func _inertia_axes() -> bool:
	var I := AeroMath.inertia_diag(0.005, 0.278, 0.126)
	return I.z < I.y and I.x < I.y


static func _sideslip_restoring() -> bool:
	# 构造：速度有 +Z 分量（正 β），侧力应指向 -Z
	var plane := FoldLibrary.find_id(planes, "classic_dart")
	var integ := FlightIntegrator.new()
	var st := FlightState.new()
	st.pos = Vector3(0, 4, 0)
	st.origin = st.pos
	st.vel = Vector3(8, 0, 2)
	st.basis = Basis.IDENTITY
	st.flying = true
	integ.step(st, plane, Vector3.ZERO, 1.0 / 120.0)
	return st.vel.z < 2.0


static func _sidewind_survive() -> bool:
	var rec: Dictionary = FoldLibrary.find_id(planes, "suzanne").get("throw", {})
	var st := _sim("suzanne", float(rec.get("speed_ms", 18.5)), float(rec.get("pitch_deg", 12.0)), Vector3(0, 0, 0.06), 8.0)
	print("    sidewind dist=%.2f t=%.2f a=%.1f" % [st.ground_distance(), st.time, rad_to_deg(st.last_alpha)])
	# 钉死：6cm/s 侧风不得在 2s 内翻成深失速
	return st.time > 1.5


static func _default_wind_ok() -> bool:
	var rec: Dictionary = FoldLibrary.find_id(planes, "suzanne").get("throw", {})
	var w := Vector3(0.4, 0.0, 0.0)
	var st := _sim("suzanne", float(rec.get("speed_ms", 6.5)), float(rec.get("pitch_deg", 8.0)), w, 16.0)
	return st.ground_distance() > 16.0 and st.time > 5.5


static func _suzanne_long_glide() -> bool:
	var rec: Dictionary = FoldLibrary.find_id(planes, "suzanne").get("throw", {})
	var st := _sim("suzanne", float(rec.get("speed_ms", 6.5)), float(rec.get("pitch_deg", 8.0)), Vector3.ZERO, 18.0)
	print("    suz_glide dist=%.2f t=%.2f maxH=%.2f a=%.1f" % [
		st.ground_distance(), st.time, st.max_alt, rad_to_deg(st.last_alpha)
	])
	# 手投不是 69 m 纪录甩投，但必须有一段真滑翔，不能 3 秒砸地
	return st.ground_distance() > 20.0 and st.time > 6.5 and st.max_alt < 4.2 and absf(st.last_alpha) < deg_to_rad(28.0)


static func _throw_power_spreads() -> bool:
	var rec: Dictionary = FoldLibrary.find_id(planes, "suzanne").get("throw", {})
	var rec_s := float(rec.get("speed_ms", 6.5))
	var lo_v := ThrowController.speed_from_power(rec_s, 0.08, false)
	var hi_v := ThrowController.speed_from_power(rec_s, 1.0, false)
	var lo := _sim("suzanne", lo_v, 8.0, Vector3.ZERO, 16.0, {}, ThrowController.alpha_from_throw(8.0, 0.08))
	var hi := _sim("suzanne", hi_v, 8.0, Vector3.ZERO, 16.0, {}, ThrowController.alpha_from_throw(8.0, 1.0))
	print("    power lo=%.1fm/%.2fs/%.2fms  hi=%.1fm/%.2fs/%.2fms" % [
		lo.ground_distance(), lo.time, lo.max_speed, hi.ground_distance(), hi.time, hi.max_speed
	])
	return hi.max_speed > lo.max_speed + 2.0 and absf(hi.ground_distance() - lo.ground_distance()) > 3.0


static func _throw_pitch_spreads() -> bool:
	var flat := _sim("suzanne", 6.5, 3.0, Vector3.ZERO, 12.0, {}, ThrowController.alpha_from_throw(3.0, 0.5))
	var loft := _sim("suzanne", 6.5, 22.0, Vector3.ZERO, 12.0, {}, ThrowController.alpha_from_throw(22.0, 0.5))
	print("    pitch flatH=%.2f loftH=%.2f" % [flat.max_alt, loft.max_alt])
	return loft.max_alt > flat.max_alt + 0.55


static func _throw_yaw_drifts() -> bool:
	var b := AeroMath.aim_basis(-90.0 + 18.0, 8.0)
	var vel := -b.z * 6.5
	return absf(vel.z) > 0.8 and vel.x > 4.0


static func _weather_rain_sinks() -> bool:
	var dry := _sim("suzanne", 6.5, 8.0, Vector3.ZERO, 14.0)
	var rain := _WX.aero(_WX.Kind.RAIN, false)
	var wet := _sim("suzanne", 6.5, 8.0, Vector3.ZERO, 14.0, {
		"wx_rho": rain["rho"], "wx_mass": rain["mass"], "wx_cd": rain["cd"], "wx_cl": rain["cl"]
	})
	print("    rain dry=%.1f wet=%.1f t=%.1f/%.1f" % [dry.ground_distance(), wet.ground_distance(), dry.time, wet.time])
	return wet.ground_distance() < dry.ground_distance() * 0.93 or wet.time < dry.time * 0.93


static func _weather_cross_drifts() -> bool:
	var w := _WX.mean_wind(_WX.Kind.CROSSWIND, false)
	var st := _sim("wide_glider", 5.2, 7.0, w, 4.0)
	return absf(st.pos.z) > 0.8


static func _indoor_still_air() -> bool:
	var w := _WX.sample_wind(_WX.Kind.GUSTY, true, Vector3(10, 2, 1), 3.4)
	return w.length() < 1e-5


static func _replay_can_pause() -> bool:
	var p := PaperPlane.new()
	var b0 := Basis.IDENTITY
	var b1 := Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK)
	p.tape = [
		{"t": 0.0, "pos": Vector3(0, 1.5, 0), "basis": b0, "vel": Vector3(5, 0, 0), "alpha": 0.1, "ld": 8.0, "tas": 5.0},
		{"t": 1.0, "pos": Vector3(6, 2.0, 0), "basis": b1, "vel": Vector3(4, 0.2, 0), "alpha": 0.2, "ld": 7.0, "tas": 4.0},
	]
	if not p.begin_replay():
		p.free()
		return false
	p.replay_t = 0.4
	p.replay_paused = true
	p._apply_replay_pose()
	var held := p.global_position.x
	p._process(0.3)
	var ok := p.replay_paused and absf(p.global_position.x - held) < 1e-4
	p.step_replay(0.2)
	ok = ok and p.replay_t > 0.55
	p.free()
	return ok


static func _aim_camera_sees_ground() -> bool:
	var hand := Vector3(0.15, 1.55, 0.0)
	for pitch in [-4.0, 12.0, 28.0]:
		var fwd := -AeroMath.aim_basis(-90.0, pitch).z
		var pose := ChaseCamera.aim_pose(hand, fwd, 1.0)
		var pos: Vector3 = pose["pos"]
		var look: Vector3 = pose["look"]
		var dir := (look - pos)
		if dir.length() < 0.5:
			return false
		dir = dir.normalized()
		# 相机在手后方上方，视线朝 +X 且压低，草地必须进画
		if pos.y < 1.4 or pos.x > hand.x - 1.2:
			return false
		if dir.x < 0.75 or dir.y > -0.08:
			return false
		if look.y > pos.y - 0.4:
			return false
	return true


static func _lands_and_stops() -> bool:
	var st := _sim("tube", 4.6, 8.0, Vector3.ZERO, 8.0)
	return st.landed and not st.flying and st.vel.length() < 0.2


static func _sim_vel(id: String, vel: Vector3, wind: Vector3, seconds: float) -> FlightState:
	var plane := FoldLibrary.find_id(planes, id)
	var integ := FlightIntegrator.new()
	var st := FlightState.new()
	st.pos = Vector3(0, 1.55, 0)
	st.origin = st.pos
	st.vel = vel
	var x := vel.normalized() if vel.length() > 0.05 else Vector3.RIGHT
	var z := x.cross(Vector3.UP)
	if z.length() < 0.05:
		z = Vector3.FORWARD
	z = z.normalized()
	var y := z.cross(x).normalized()
	st.basis = Basis(x, y, z).rotated(z, deg_to_rad(ThrowController.LAUNCH_ALPHA_DEG)).orthonormalized()
	st.flying = true
	var t := 0.0
	var dt := 1.0 / 120.0
	while t < seconds and st.flying:
		integ.step(st, plane, wind, dt)
		t += dt
	return st
