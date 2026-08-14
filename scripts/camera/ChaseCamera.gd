class_name ChaseCamera
extends Camera3D
## 电影级跟拍：出手推近 → 侧后跟 → 侧影 → 低机位掠草 → 落地定格。

var thrower: ThrowController
var plane: PaperPlane
var zoom := 1.0
var orbit_yaw := 42.0
var orbit_pitch := 16.0
var orbit_dist := 2.35

var _shot_t := 0.0
var _smooth_pos := Vector3.ZERO
var _smooth_look := Vector3.ZERO
var _ready_follow := false
var _prev_phase: int = -1


func setup(t: ThrowController, p: PaperPlane) -> void:
	thrower = t
	plane = p
	fov = 50.0
	near = 0.08
	far = 600.0
	current = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if _inspecting():
				orbit_dist = clampf(orbit_dist * 0.88, 0.55, 8.0)
			else:
				zoom = clampf(zoom * 0.9, 0.55, 2.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _inspecting():
				orbit_dist = clampf(orbit_dist * 1.12, 0.55, 8.0)
			else:
				zoom = clampf(zoom * 1.1, 0.55, 2.2)
	if event is InputEventMouseMotion and _inspecting():
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			orbit_yaw -= event.relative.x * 0.22
			orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.18, -12.0, 78.0)


func _inspecting() -> bool:
	return thrower != null and thrower.phase == ThrowController.Phase.REPLAY


func _process(dt: float) -> void:
	if thrower == null or plane == null:
		return
	var phase: int = thrower.phase
	var flying := phase == ThrowController.Phase.FLY
	var landed := phase == ThrowController.Phase.LANDED and plane.state.time > 0.05
	if phase != _prev_phase:
		if phase == ThrowController.Phase.FLY:
			_shot_t = 0.0
			_ready_follow = false
		if phase == ThrowController.Phase.REPLAY:
			_ready_follow = false
			orbit_yaw = 48.0
			orbit_pitch = 18.0
			orbit_dist = 2.2
		_prev_phase = phase
	if phase == ThrowController.Phase.REPLAY:
		_inspect_rig()
	elif flying or landed:
		_cine_follow(dt, landed)
	else:
		_aim_rig()
		_ready_follow = false


func _inspect_rig() -> void:
	var ppos := plane.global_position
	var yaw := deg_to_rad(orbit_yaw)
	var pit := deg_to_rad(orbit_pitch)
	var offset := Vector3(cos(pit) * sin(yaw), sin(pit), cos(pit) * cos(yaw)) * orbit_dist
	var pos := ppos + offset
	pos.y = maxf(pos.y, 0.28)
	global_position = pos
	var look := ppos + Vector3(0.0, 0.02, 0.0)
	if look.distance_to(pos) > 0.05:
		look_at(look, Vector3.UP)
	fov = 40.0 if plane.replay_paused else 46.0


func _aim_rig() -> void:
	# 世界锁定过肩：相机在水平投掷方向后方/上方，看向机身前下方跑道。
	# 旧 impl 看点贴在手上，12° 仰角把地平线顶出画面，底部 HUD 再盖住仅剩的草地。
	var pose := aim_pose(thrower.hand_position(), -thrower.aim_basis().z, zoom)
	global_position = pose["pos"]
	var look: Vector3 = pose["look"]
	if look.distance_to(global_position) > 0.08:
		look_at(look, Vector3.UP)
	fov = 50.0


static func aim_pose(hand: Vector3, throw_fwd: Vector3, zoom_v: float) -> Dictionary:
	var z := clampf(zoom_v, 0.55, 2.2)
	var flat := Vector3(throw_fwd.x, 0.0, throw_fwd.z)
	if flat.length_squared() < 0.04:
		flat = Vector3.RIGHT
	flat = flat.normalized()
	var right := flat.cross(Vector3.UP)
	if right.length_squared() < 1e-5:
		right = Vector3.FORWARD
	right = right.normalized()
	var pos := hand - flat * (2.15 * z) + Vector3.UP * (1.05 * z) + right * (1.15 * z)
	pos.y = maxf(pos.y, 1.35)
	var look := hand + flat * (0.35 * z) + Vector3(0.0, -0.08, 0.0)
	look.y = maxf(look.y, 0.25)
	return {"pos": pos, "look": look}


func _cine_follow(dt: float, landed: bool) -> void:
	if not landed:
		_shot_t += dt
	var ppos := plane.global_position
	var basis := plane.global_transform.basis
	var vel: Vector3 = plane.state.vel
	if thrower.phase == ThrowController.Phase.REPLAY and vel.length() < 0.2:
		vel = basis.x * 5.0
	var fwd := vel.normalized() if vel.length() > 0.35 else basis.x
	# 机头朝天/朝地时改用水平航向，避免镜头只剩天空
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	if flat.length_squared() < 0.04:
		flat = Vector3(basis.x.x, 0.0, basis.x.z)
	if flat.length_squared() < 0.04:
		flat = Vector3(1.0, 0.0, 0.0)
	fwd = flat.normalized()
	var right := fwd.cross(Vector3.UP)
	if right.length_squared() < 1e-5:
		right = Vector3.FORWARD
	right = right.normalized()
	var up := Vector3.UP

	var shot := _shot_params(_shot_t, landed, vel.length())
	var back := float(shot.back)
	var side := float(shot.side)
	var height := float(shot.height)
	var lead := float(shot.lead)
	var look_up := float(shot.look_up)
	var offset := -fwd * back * zoom + right * side * zoom + up * height * zoom
	var desired := ppos + offset
	desired.y = maxf(desired.y, ppos.y + 0.85)
	# 预判看点压在机身附近，保证草地进画
	var look := ppos + fwd * lead + Vector3(0, look_up, 0)
	if landed:
		desired = ppos - fwd * (3.2 * zoom) + right * (1.8 * zoom) + Vector3.UP * (1.7 * zoom)
		desired.y = maxf(desired.y, 1.4)
		look = ppos + Vector3(0, 0.06, 0)

	if not _ready_follow:
		_smooth_pos = desired
		_smooth_look = look
		_ready_follow = true
	else:
		var pos_k := 1.0 - exp(-dt * float(shot.pos_lag))
		var look_k := 1.0 - exp(-dt * float(shot.look_lag))
		_smooth_pos = _smooth_pos.lerp(desired, pos_k)
		_smooth_look = _smooth_look.lerp(look, look_k)
	_smooth_pos.y = maxf(_smooth_pos.y, 0.36)
	global_position = _smooth_pos
	if _smooth_look.distance_to(_smooth_pos) > 0.05:
		look_at(_smooth_look, Vector3.UP)
	fov = lerpf(fov, shot.fov, 1.0 - exp(-dt * 2.4))


func _shot_params(t: float, landed: bool, speed: float) -> Dictionary:
	# 按飞行时间切镜，短航也完整走完前两镜
	var a: Dictionary
	var b: Dictionary
	var u := 0.0
	if landed:
		a = _shot(3.2, 1.8, 1.7, 0.12, 0.06, 48.0, 3.5, 4.0)
		return a
	if t < 0.75:
		a = _shot(1.15, 0.35, 0.42, 0.18, 0.06, 40.0, 7.5, 9.0)
		b = _shot(1.9, 0.85, 0.72, 0.55, 0.08, 46.0, 4.2, 5.5)
		u = t / 0.75
	elif t < 2.4:
		a = _shot(1.9, 0.85, 0.72, 0.55, 0.08, 46.0, 4.2, 5.5)
		b = _shot(2.4, 1.35, 0.55, 0.85, 0.06, 48.0, 3.2, 4.4)
		u = (t - 0.75) / 1.65
	elif t < 4.2:
		a = _shot(2.4, 1.35, 0.55, 0.85, 0.06, 48.0, 3.2, 4.4)
		b = _shot(1.6, -1.55, 0.38, 0.70, 0.12, 44.0, 2.8, 3.6)
		u = (t - 2.4) / 1.8
	else:
		a = _shot(1.6, -1.55, 0.38, 0.70, 0.12, 44.0, 2.8, 3.6)
		b = _shot(3.1, 0.25, 1.35, 0.95, 0.16, 50.0, 2.2, 3.0)
		u = clampf((t - 4.2) / 2.4, 0.0, 1.0)
	# 慢速滑翔时略拉远，避免贴机
	var dist_boost := clampf((6.5 - speed) * 0.08, 0.0, 0.45)
	var out := _lerp_shot(a, b, smoothstep(0.0, 1.0, u))
	out.back = float(out.back) + dist_boost
	return out


func _shot(back: float, side: float, height: float, lead: float, look_up: float, fov_v: float, pos_lag: float, look_lag: float) -> Dictionary:
	return {
		"back": back,
		"side": side,
		"height": height,
		"lead": lead,
		"look_up": look_up,
		"fov": fov_v,
		"pos_lag": pos_lag,
		"look_lag": look_lag,
	}


func _lerp_shot(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var o := {}
	for k in a.keys():
		o[k] = lerpf(float(a[k]), float(b[k]), u)
	return o
