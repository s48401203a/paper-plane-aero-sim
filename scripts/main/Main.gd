extends Node3D
## 纸飞机气动模拟入口：试飞场 + 折法切换 + 投掷。

const _Hangar := preload("res://scripts/world/Hangar.gd")
const _Playfield := preload("res://scripts/world/Playfield.gd")

var playfield: Node3D
var plane: PaperPlane
var thrower: ThrowController
var camera: ChaseCamera
var hud: HUD
var sock: Node3D


func _ready() -> void:
	if "--self-test" in OS.get_cmdline_user_args():
		# 退出要等一帧，这一帧里场景还没搭起来，别让 _process 去摸空引用
		set_process(false)
		var err := AeroChecks.run()
		get_tree().quit(err)
		return
	if OS.has_feature("web"):
		Engine.max_fps = 60
		Engine.physics_ticks_per_second = 60
	_build()


func _build() -> void:
	_spawn_venue()

	plane = PaperPlane.new()
	plane.name = "PaperPlane"
	add_child(plane)

	thrower = ThrowController.new()
	thrower.name = "Throw"
	add_child(thrower)
	thrower.thrown.connect(_on_thrown)
	thrower.reset_requested.connect(_reset_throw)
	plane.landed.connect(thrower.on_landed)

	camera = ChaseCamera.new()
	camera.name = "ChaseCam"
	camera.current = true
	add_child(camera)
	camera.setup(thrower, plane)

	hud = HUD.new()
	add_child(hud)
	hud.setup(thrower, plane)

	GameState.plane_changed.connect(_on_plane_changed)
	GameState.venue_changed.connect(_on_venue_changed)
	GameState.weather_changed.connect(_on_weather_changed)
	if PlaneCatalog.count() == 0:
		push_error("折法图鉴为空")
	if not PlaneCatalog.by_id.has(GameState.selected_id) and PlaneCatalog.count() > 0:
		GameState.selected_id = str(PlaneCatalog.planes[0]["id"])
	_apply_current()
	_reset_throw()


func _apply_current() -> void:
	var spec := GameState.current_plane()
	if spec.is_empty():
		push_error("当前折法取不到参数，飞机未应用: %s" % GameState.selected_id)
		return
	plane.apply_spec(spec)
	plane.set_trim_deg(GameState.trim_deg)
	thrower.apply_recommended()


func _on_plane_changed(_id: String) -> void:
	_apply_current()
	_reset_throw()


func _reset_throw() -> void:
	plane.stop_replay()
	thrower.phase = ThrowController.Phase.AIM
	thrower.power = 0.0
	thrower.charging = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var b := _plane_basis_from_aim()
	plane.reset_on_hand(thrower.hand_position(), b)
	if hud and hud._result:
		hud._result.visible = false


func _start_replay() -> void:
	if thrower.phase != ThrowController.Phase.LANDED and thrower.phase != ThrowController.Phase.REPLAY:
		return
	if plane.begin_replay():
		thrower.phase = ThrowController.Phase.REPLAY
		if hud and hud._result:
			hud._result.visible = true
			hud._result.text = "回放  空格暂停  ·  鼠标绕机看姿态  ·  ← → 逐帧"


func _plane_basis_from_aim() -> Basis:
	var fwd := -thrower.aim_basis().z
	var x := fwd.normalized()
	var z := x.cross(Vector3.UP)
	if z.length() < 0.05:
		z = Vector3.FORWARD
	z = z.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


func _spawn_venue() -> void:
	if playfield:
		remove_child(playfield)
		playfield.free()
		playfield = null
	if GameState.venue_indoor:
		playfield = _Hangar.new()
	else:
		playfield = _Playfield.new()
	playfield.name = "Playfield"
	add_child(playfield)
	playfield.build()
	sock = playfield.get_node_or_null("WindSock")
	_on_weather_changed(GameState.weather)


func _on_venue_changed(_indoor: bool) -> void:
	_spawn_venue()
	_reset_throw()


func _on_weather_changed(kind: int) -> void:
	if playfield == null:
		push_error("场地尚未生成，天气未应用")
		return
	if not playfield.has_method("apply_weather"):
		push_error("场地 %s 没有 apply_weather，天气未应用" % playfield.get_class())
		return
	playfield.apply_weather(kind)


func _on_thrown(origin: Vector3, velocity: Vector3, _aim: Basis) -> void:
	var b := Basis.IDENTITY
	var x := velocity.normalized()
	var z := x.cross(Vector3.UP)
	if z.length() < 0.05:
		z = Vector3.FORWARD
	z = z.normalized()
	var y := z.cross(x).normalized()
	var alpha := thrower.launch_alpha_deg()
	var bank := thrower.launch_bank_deg()
	b = Basis(x, y, z).rotated(z, deg_to_rad(alpha)).rotated(x, deg_to_rad(bank)).orthonormalized()
	var clean := velocity
	# 只清掉瞄准跑道时的数值噪声，侧向出手必须保留
	if absf(thrower.yaw + 90.0) < 0.7 and absf(clean.z) < 0.015:
		clean.z = 0.0
	plane.launch(origin, clean, b, thrower.launch_omega())


func _process(_dt: float) -> void:
	if thrower.phase == ThrowController.Phase.AIM or thrower.phase == ThrowController.Phase.CHARGE:
		plane.global_position = thrower.hand_position()
		plane.global_transform.basis = _plane_basis_from_aim()
	elif thrower.phase == ThrowController.Phase.REPLAY:
		if hud and hud._result:
			hud._result.visible = true
			if plane.replay_paused:
				hud._result.text = "已暂停  %.2f / %.2f s  ·  空格继续  ·  拖鼠标绕机  ·  P 重头" % [
					plane.replay_t, plane.replay_end_t()
				]
			else:
				hud._result.text = "回放  %.2f / %.2f s  ·  空格暂停  ·  拖鼠标绕机观察" % [
					plane.replay_t, plane.replay_end_t()
				]
	if sock:
		var w := GameState.live_wind(sock.global_position)
		if w.length() > 0.05:
			sock.look_at(sock.global_position + w.normalized() + Vector3(0, -0.15, 0), Vector3.UP)
			sock.rotate_object_local(Vector3.RIGHT, deg_to_rad(90.0))
	_hotkeys()


func _hotkeys() -> void:
	if Input.is_physical_key_pressed(KEY_BRACKETLEFT):
		GameState.set_wind(GameState.wind * 0.992)
	if Input.is_physical_key_pressed(KEY_BRACKETRIGHT):
		var w := GameState.wind
		if w.length() < 0.05:
			w = Vector3(1, 0, 0)
		GameState.set_wind(w.normalized() * minf(w.length() * 1.008 + 0.002, 12.0))
	if Input.is_physical_key_pressed(KEY_MINUS):
		GameState.set_wind(GameState.wind.rotated(Vector3.UP, -0.02))
	if Input.is_physical_key_pressed(KEY_EQUAL):
		GameState.set_wind(GameState.wind.rotated(Vector3.UP, 0.02))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			var i := 0
			for p in PlaneCatalog.planes:
				if str(p.get("id", "")) == GameState.selected_id:
					GameState.select_index((i + 1) % PlaneCatalog.count())
					break
				i += 1
		elif event.keycode == KEY_COMMA:
			GameState.trim_deg = clampf(GameState.trim_deg - 0.5, -6.0, 6.0)
			plane.set_trim_deg(GameState.trim_deg)
		elif event.keycode == KEY_PERIOD:
			GameState.trim_deg = clampf(GameState.trim_deg + 0.5, -6.0, 6.0)
			plane.set_trim_deg(GameState.trim_deg)
		elif event.keycode >= KEY_1 and event.keycode <= KEY_9:
			GameState.select_index(event.keycode - KEY_1)
		elif event.keycode == KEY_0:
			GameState.select_index(9)
		elif event.keycode == KEY_P:
			_start_replay()
		elif event.keycode == KEY_SPACE and thrower.phase == ThrowController.Phase.REPLAY:
			plane.toggle_replay_pause()
		elif event.keycode == KEY_LEFT and thrower.phase == ThrowController.Phase.REPLAY:
			plane.step_replay(-0.08)
		elif event.keycode == KEY_RIGHT and thrower.phase == ThrowController.Phase.REPLAY:
			plane.step_replay(0.08)
		elif event.keycode == KEY_V:
			GameState.set_indoor(not GameState.venue_indoor)
		elif event.keycode == KEY_F:
			GameState.cycle_weather()
