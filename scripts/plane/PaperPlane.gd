class_name PaperPlane
extends Node3D

const _Hangar := preload("res://scripts/world/Hangar.gd")

signal landed(stats: Dictionary)

var spec: Dictionary = {}
var state := FlightState.new()
var integrator := FlightIntegrator.new()
var mesh_node: PaperPlaneMesh
var trail: MeshInstance3D
var path: PackedVector3Array = PackedVector3Array()
var tape: Array[Dictionary] = []
var replaying := false
var replay_paused := false
var replay_t := 0.0
var _trim_extra := 0.0
var _last_sample := -1.0
var _gizmo: MeshInstance3D


func _ready() -> void:
	mesh_node = PaperPlaneMesh.new()
	add_child(mesh_node)
	trail = MeshInstance3D.new()
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.albedo_color = Color(1.0, 0.95, 0.8, 0.7)
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.vertex_color_use_as_albedo = true
	trail.material_override = tmat
	add_child(trail)
	# 轨迹画在世界空间，避免挂在飞机节点下跟着转
	trail.top_level = true
	_gizmo = MeshInstance3D.new()
	_gizmo.name = "AttitudeGizmo"
	_gizmo.visible = false
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.vertex_color_use_as_albedo = true
	_gizmo.material_override = gmat
	add_child(_gizmo)


func apply_spec(p: Dictionary) -> void:
	spec = p.duplicate(true)
	if spec.has("aero") and spec["aero"] is Dictionary:
		var a0: Dictionary = spec["aero"]
		if not a0.has("cm0_base"):
			a0["cm0_base"] = float(a0.get("cm0", 0.03))
		spec["aero"] = a0
	if mesh_node:
		mesh_node.rebuild(spec)
	reset_on_hand(Vector3(0.0, 1.55, 0.0), Basis.IDENTITY)


func set_trim_deg(deg: float) -> void:
	_trim_extra = deg
	if spec.has("aero") and spec["aero"] is Dictionary:
		var a: Dictionary = spec["aero"].duplicate()
		var base := float(a.get("cm0_base", a.get("cm0", 0.03)))
		a["cm0_base"] = base
		a["cm0"] = base + deg * 0.004
		spec["aero"] = a


func reset_on_hand(hand_pos: Vector3, hand_basis: Basis) -> void:
	state = FlightState.new()
	state.pos = hand_pos
	state.basis = hand_basis
	state.vel = Vector3.ZERO
	state.omega = Vector3.ZERO
	state.flying = false
	state.landed = false
	state.origin = hand_pos
	path.clear()
	tape.clear()
	replaying = false
	replay_paused = false
	replay_t = 0.0
	_last_sample = -1.0
	_show_gizmo(false)
	global_position = hand_pos
	global_transform.basis = hand_basis
	if mesh_node:
		mesh_node.show_tag(true)
	_refresh_trail()


func launch(origin: Vector3, velocity: Vector3, basis: Basis, spin: Vector3 = Vector3.ZERO) -> void:
	state = FlightState.new()
	state.pos = origin
	state.vel = velocity
	state.basis = basis.orthonormalized()
	state.omega = spin
	state.flying = true
	state.landed = false
	state.origin = origin
	state.max_alt = origin.y
	state.max_speed = velocity.length()
	path.clear()
	tape.clear()
	replaying = false
	replay_t = 0.0
	_last_sample = -1.0
	path.append(origin)
	tape.append(_sample_dict(0.0, origin, basis, velocity))
	replay_paused = false
	_show_gizmo(false)
	global_position = origin
	global_transform.basis = basis
	if mesh_node:
		mesh_node.show_tag(false)


func _physics_process(dt: float) -> void:
	if replaying:
		return
	if not state.flying:
		return
	var live := _live_spec()
	var wind: Vector3 = GameState.live_wind(state.pos)
	integrator.step(state, live, wind, dt)
	global_position = state.pos
	global_transform.basis = state.basis
	if state.time - _last_sample >= 0.04:
		tape.append(_sample_dict(state.time, state.pos, state.basis, state.vel))
		_last_sample = state.time
	if path.is_empty() or path[path.size() - 1].distance_to(state.pos) > 0.12:
		path.append(state.pos)
		if path.size() > 900:
			path = path.slice(path.size() - 900)
		_refresh_trail()
	if state.landed:
		_finish()


func _process(dt: float) -> void:
	if not replaying or tape.size() < 2:
		return
	if not replay_paused:
		replay_t += dt * 0.9
	_apply_replay_pose()


func _sample_dict(t: float, pos: Vector3, basis: Basis, vel: Vector3) -> Dictionary:
	return {
		"t": t,
		"pos": pos,
		"basis": basis,
		"vel": vel,
		"alpha": state.last_alpha,
		"ld": state.last_ld,
		"tas": state.last_airspeed,
	}


func _apply_replay_pose() -> void:
	if tape.is_empty():
		return
	var end_t := float(tape[tape.size() - 1].get("t", 0.0))
	if replay_t >= end_t:
		replay_t = end_t
		replay_paused = true
	if replay_t < 0.0:
		replay_t = 0.0
	var i := 0
	while i < tape.size() - 1 and float(tape[i + 1].get("t", 0.0)) < replay_t:
		i += 1
	var a: Dictionary = tape[i]
	var b: Dictionary = tape[mini(i + 1, tape.size() - 1)]
	var t0 := float(a.get("t", 0.0))
	var t1 := float(b.get("t", t0 + 0.04))
	var u := 0.0 if t1 <= t0 else clampf((replay_t - t0) / (t1 - t0), 0.0, 1.0)
	var pos: Vector3 = (a["pos"] as Vector3).lerp(b["pos"] as Vector3, u)
	var ba: Basis = a["basis"]
	var bb: Basis = b["basis"]
	var basis := Basis(Quaternion(ba).slerp(Quaternion(bb), u))
	if is_inside_tree():
		global_position = pos
		global_transform.basis = basis
	else:
		position = pos
		transform.basis = basis
	state.pos = pos
	state.basis = basis
	state.time = replay_t
	var va: Vector3 = a.get("vel", Vector3.ZERO)
	var vb: Vector3 = b.get("vel", va)
	state.vel = va.lerp(vb, u)
	state.last_airspeed = lerpf(float(a.get("tas", 0.0)), float(b.get("tas", 0.0)), u)
	state.last_alpha = lerpf(float(a.get("alpha", 0.0)), float(b.get("alpha", 0.0)), u)
	state.last_ld = lerpf(float(a.get("ld", 0.0)), float(b.get("ld", 0.0)), u)
	_show_gizmo(replay_paused)


func toggle_replay_pause() -> void:
	if not replaying:
		return
	replay_paused = not replay_paused
	if replay_t >= replay_end_t() - 1e-3 and not replay_paused:
		replay_t = 0.0
	_show_gizmo(replay_paused)


func step_replay(delta_s: float) -> void:
	if not replaying:
		return
	replay_paused = true
	replay_t = clampf(replay_t + delta_s, 0.0, replay_end_t())
	_apply_replay_pose()


func replay_end_t() -> float:
	if tape.is_empty():
		return 0.0
	return float(tape[tape.size() - 1].get("t", 0.0))


func begin_replay() -> bool:
	if tape.size() < 2:
		return false
	replaying = true
	replay_paused = false
	replay_t = 0.0
	if mesh_node:
		mesh_node.show_tag(false)
	_apply_replay_pose()
	return true


func stop_replay() -> void:
	replaying = false
	replay_paused = false
	_show_gizmo(false)


func _show_gizmo(on: bool) -> void:
	if _gizmo == null:
		return
	_gizmo.visible = on
	if not on:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var o := Vector3.ZERO
	im.surface_set_color(Color(0.95, 0.25, 0.2))
	im.surface_add_vertex(o)
	im.surface_add_vertex(Vector3(0.28, 0, 0))
	im.surface_set_color(Color(0.25, 0.85, 0.3))
	im.surface_add_vertex(o)
	im.surface_add_vertex(Vector3(0, 0.22, 0))
	im.surface_set_color(Color(0.25, 0.5, 1.0))
	im.surface_add_vertex(o)
	im.surface_add_vertex(Vector3(0, 0, 0.22))
	im.surface_end()
	_gizmo.mesh = im


func _live_spec() -> Dictionary:
	var live: Dictionary = spec.duplicate(true)
	var mods: Dictionary = GameState.aero_mods()
	live["wx_rho"] = float(mods.get("rho", 1.0))
	live["wx_mass"] = float(mods.get("mass", 1.0))
	live["wx_cd"] = float(mods.get("cd", 1.0))
	live["wx_cl"] = float(mods.get("cl", 1.0))
	if GameState.venue_indoor:
		live["y_max"] = _Hangar.HEIGHT - 0.15
		live["z_max"] = _Hangar.HALF_W - 0.12
		live["x_max"] = _Hangar.LEN - 0.2
		live["x_min"] = -3.6
	return live


func _finish() -> void:
	var stats := {
		"id": str(spec.get("id", "")),
		"name_zh": str(spec.get("name_zh", "")),
		"distance_m": state.ground_distance(),
		"path_m": state.path_length,
		"time_s": state.time,
		"max_alt_m": state.max_alt,
		"max_speed_ms": state.max_speed,
		"land_speed_ms": state.vel.length(),
	}
	GameState.record_flight(stats)
	landed.emit(stats)


func _refresh_trail() -> void:
	var im := ImmediateMesh.new()
	if path.size() >= 2:
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for i in path.size():
			var t := float(i) / float(path.size())
			im.surface_set_color(Color(1.0, 0.92, 0.7, 0.15 + 0.7 * t))
			im.surface_add_vertex(path[i] + Vector3(0, 0.02, 0))
		im.surface_end()
	trail.mesh = im
	trail.global_position = Vector3.ZERO
	trail.global_transform.basis = Basis.IDENTITY
