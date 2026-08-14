class_name ThrowController
extends Node

signal thrown(origin: Vector3, velocity: Vector3, basis: Basis)
signal reset_requested
signal charge_changed(ratio: float)

enum Phase { AIM, CHARGE, FLY, LANDED, REPLAY }

var phase: Phase = Phase.AIM
var yaw := -90.0
var pitch := 8.0
var power := 0.0
var charging := false
const PITCH_MIN := -4.0
const PITCH_MAX := 28.0
const SPEED_MIN := 2.2
const SPEED_MAX := 14.0
const HAND_HEIGHT := 1.55
const LAUNCH_ALPHA_DEG := 3.5


func _ready() -> void:
	# Web 不锁鼠标：Cmd+R / 系统快捷键才能用，也不会弹出“按 Esc 显示光标”
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var rec: Variant = GameState.current_plane().get("throw", {})
	if rec is Dictionary:
		pitch = float((rec as Dictionary).get("pitch_deg", 8.0))


func capture_pointer() -> void:
	if OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func apply_recommended() -> void:
	var rec: Dictionary = GameState.current_plane().get("throw", {})
	pitch = float(rec.get("pitch_deg", 8.0))
	power = 0.0
	charging = false
	phase = Phase.AIM
	# 不重置 yaw：方向由玩家自己瞄


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.meta_pressed or event.ctrl_pressed or event.alt_pressed:
			return
		if event.keycode == KEY_R:
			reset_requested.emit()
	if event is InputEventMouseMotion:
		var look := false
		if OS.has_feature("web"):
			look = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		else:
			look = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if look and (phase == Phase.AIM or phase == Phase.CHARGE):
			yaw -= event.relative.x * 0.08
			pitch = clampf(pitch - event.relative.y * 0.06, PITCH_MIN, PITCH_MAX)
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(dt: float) -> void:
	if phase == Phase.AIM or phase == Phase.CHARGE:
		if Input.is_key_pressed(KEY_Q):
			yaw += 40.0 * dt
		if Input.is_key_pressed(KEY_E):
			yaw -= 40.0 * dt
		if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if phase == Phase.AIM:
				phase = Phase.CHARGE
				charging = true
				power = 0.12
			power = minf(power + dt * 0.55, 1.0)
			charge_changed.emit(power)
		elif phase == Phase.CHARGE:
			_do_throw()
	elif phase == Phase.LANDED:
		pass
	elif phase == Phase.REPLAY:
		pass


func _do_throw() -> void:
	charging = false
	phase = Phase.FLY
	var rec: Dictionary = GameState.current_plane().get("throw", {})
	var rec_speed := float(rec.get("speed_ms", 6.0))
	var indoor := GameState.venue_indoor
	var speed := speed_from_power(rec_speed, power, indoor)
	var basis := aim_basis()
	var origin := hand_position()
	var vel := -basis.z * speed
	charge_changed.emit(0.0)
	thrown.emit(origin, vel, basis)


static func speed_from_power(rec_speed: float, power_v: float, indoor: bool) -> float:
	# 轻点：约半速，立刻沉下去滑；满蓄：明显更快，能冲高/失速
	var u := pow(clampf(power_v, 0.0, 1.0), 0.82)
	var lo := rec_speed * 0.48
	var hi := rec_speed * (1.95 if indoor else 1.62)
	return clampf(lerpf(lo, hi, u), SPEED_MIN, SPEED_MAX)


static func alpha_from_throw(pitch_deg: float, power_v: float) -> float:
	# 轻送 + 高仰角 = 大迎角抛；满力平送 = 小迎角穿刺
	return clampf(1.0 + pitch_deg * 0.22 - power_v * 3.2, -1.5, 16.0)


static func bank_from_yaw(yaw_deg: float) -> float:
	var off := yaw_deg + 90.0
	return clampf(-off * 0.12, -18.0, 18.0)


static func omega_from_throw(pitch_deg: float, power_v: float, bank_deg: float) -> Vector3:
	var q := (power_v - 0.35) * 1.8 + pitch_deg * 0.015
	return Vector3(deg_to_rad(bank_deg) * 1.1, 0.0, clampf(q, -0.4, 2.8))


func launch_alpha_deg() -> float:
	return alpha_from_throw(pitch, power)


func launch_bank_deg() -> float:
	return bank_from_yaw(yaw)


func launch_omega() -> Vector3:
	return omega_from_throw(pitch, power, launch_bank_deg())


func aim_basis() -> Basis:
	return AeroMath.aim_basis(yaw, pitch)


func hand_position() -> Vector3:
	return Vector3(0.15, HAND_HEIGHT, 0.0)


func look_target() -> Vector3:
	return hand_position() + -aim_basis().z * 1.4


func on_landed(_stats: Dictionary) -> void:
	phase = Phase.LANDED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func current_speed_preview() -> float:
	var rec: Dictionary = GameState.current_plane().get("throw", {})
	var rec_speed := float(rec.get("speed_ms", 6.0))
	if power < 0.02:
		return rec_speed
	return speed_from_power(rec_speed, power, GameState.venue_indoor)
