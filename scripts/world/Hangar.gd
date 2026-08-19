class_name Hangar
extends Node3D
## 室内比赛馆：静风、标尺跑道、可撞墙/顶。参考纸飞机纪录馆的长空间。

const LEN := 78.0
const HALF_W := 7.4
const HEIGHT := 10.2


func build() -> void:
	_add_lights()
	_add_env()
	_add_shell()
	_add_floor()
	_add_marks()
	_add_bleachers()
	_add_banner()
	_add_pad()


func apply_weather(_kind: int) -> void:
	pass


func _window(pos: Vector3) -> void:
	var mat := WorldKit.plain_mat(Color(0.62, 0.78, 0.92), 0.12, 0.05)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.92, 1.0)
	mat.emission_energy_multiplier = 0.55
	WorldKit.add_mesh(self, WorldKit.box(Vector3(4.4, 2.5, 0.06)), pos, mat)


func _box(size: Vector3, pos: Vector3, col: Color, name := "") -> MeshInstance3D:
	return WorldKit.add_mesh(self, WorldKit.box(size), pos, WorldKit.plain_mat(col, 0.82), name)


func _add_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, 20, 0)
	sun.light_color = Color(0.95, 0.93, 0.88)
	sun.light_energy = 0.55
	sun.shadow_enabled = false
	add_child(sun)
	var xs := [8.0, 22.0, 36.0, 50.0, 64.0]
	for x in xs:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, HEIGHT - 0.8, 0.0)
		lamp.light_color = Color(1.0, 0.96, 0.86)
		lamp.light_energy = 1.35
		lamp.omni_range = 16.0
		lamp.shadow_enabled = false
		add_child(lamp)


func _add_env() -> void:
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.72, 0.82)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.82, 0.88)
	e.ambient_light_energy = 0.78
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_density = 0.0018
	e.fog_light_color = Color(0.84, 0.88, 0.92)
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.98
	e.adjustment_contrast = 1.04
	env.environment = e
	add_child(env)


func _add_shell() -> void:
	var wall := Color(0.86, 0.87, 0.88)
	var trim := Color(0.55, 0.56, 0.58)
	_box(Vector3(LEN + 8.0, HEIGHT, 0.28), Vector3(LEN * 0.5 - 2.0, HEIGHT * 0.5, HALF_W + 0.14), wall)
	_box(Vector3(LEN + 8.0, HEIGHT, 0.28), Vector3(LEN * 0.5 - 2.0, HEIGHT * 0.5, -HALF_W - 0.14), wall)
	_box(Vector3(0.36, HEIGHT, HALF_W * 2.0 + 0.6), Vector3(LEN + 0.2, HEIGHT * 0.5, 0.0), wall)
	_box(Vector3(0.36, HEIGHT, HALF_W * 2.0 + 0.6), Vector3(-4.2, HEIGHT * 0.5, 0.0), wall)
	_box(Vector3(LEN + 10.0, 0.22, HALF_W * 2.0 + 2.0), Vector3(LEN * 0.5 - 2.0, HEIGHT + 0.1, 0.0), Color(0.62, 0.64, 0.66))
	# 侧窗（自发光，像下午阳光打进来）
	for i in 6:
		var x := 6.0 + float(i) * 12.0
		_window(Vector3(x, 5.6, HALF_W + 0.22))
		_window(Vector3(x, 5.6, -HALF_W - 0.22))
	# 屋架
	for i in 8:
		var x := 4.0 + float(i) * 9.0
		_box(Vector3(0.16, 0.16, HALF_W * 2.0), Vector3(x, HEIGHT - 0.35, 0.0), trim)


func _add_floor() -> void:
	var floor := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(LEN + 10.0, 0.08, HALF_W * 2.0 + 1.2)
	floor.mesh = box
	floor.position = Vector3(LEN * 0.5 - 2.0, -0.04, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hangar_floor.gdshader") as Shader
	floor.material_override = mat
	add_child(floor)


func _add_marks() -> void:
	var d := 10
	while d <= 70:
		_box(Vector3(0.06, 0.01, 3.2), Vector3(float(d), 0.01, 0.0), Color(0.96, 0.93, 0.82))
		WorldKit.add_label3d(self, "%d m" % d, 48, Vector3(float(d), 0.42, -3.4), Color(0.95, 0.92, 0.82))
		d += 10
	WorldKit.add_label3d(self, "投掷线  0 m   ·   室内比赛馆", 42, Vector3(-0.2, 0.55, -2.6), Color(0.96, 0.9, 0.72))


func _add_bleachers() -> void:
	for side in [-1.0, 1.0]:
		for k in 3:
			_box(
				Vector3(28.0, 0.28, 1.1),
				Vector3(18.0, 0.28 + float(k) * 0.42, side * (HALF_W - 1.0 - float(k) * 0.55)),
				Color(0.42, 0.22, 0.18)
			)


func _add_banner() -> void:
	var ban := WorldKit.add_label3d(self, "室内赛道  78 m    静风比赛条件", 72, Vector3(LEN - 0.4, 6.2, 0.0), Color(0.98, 0.94, 0.82), false)
	ban.rotate_y(deg_to_rad(-90.0))
	_box(Vector3(0.08, 2.2, 10.0), Vector3(LEN - 0.05, 6.2, 0.0), Color(0.18, 0.28, 0.48))


func _add_pad() -> void:
	_box(Vector3(2.6, 0.05, 1.8), Vector3(0.0, 0.03, 0.0), Color(0.62, 0.48, 0.28), "Pad")
