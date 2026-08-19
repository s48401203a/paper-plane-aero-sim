class_name Playfield
extends Node3D
## 中等品质夏日试飞场：草地跑道、分层树冠、云、围栏、看台。

const _WeatherFx := preload("res://scripts/world/WeatherFx.gd")

const FIELD_LEN := 360.0
const FIELD_HALF_W := 36.0

var _fx: Node3D
var _env_node: WorldEnvironment
var _sun_node: DirectionalLight3D
var _bark: StandardMaterial3D
var _leaf: Array[StandardMaterial3D] = []
var _wood: StandardMaterial3D
var _cloth: StandardMaterial3D
var _cloud_mat: StandardMaterial3D


func build() -> void:
	_make_mats()
	_add_sun()
	_add_env()
	_add_ground()
	_add_clouds()
	_add_markers()
	_add_trees()
	_add_fence()
	_add_benches()
	_add_pad()
	_add_windsock()
	_add_horizon_hills()
	_add_flags()
	_fx = _WeatherFx.new()
	_fx.name = "WeatherFx"
	add_child(_fx)
	_fx.setup(_env_node, _sun_node, false)


func apply_weather(kind: int) -> void:
	if _fx:
		_fx.call("apply", kind)


func _make_mats() -> void:
	_bark = WorldKit.plain_mat(Color(0.34, 0.22, 0.13), 0.92)
	for c in [Color(0.26, 0.56, 0.16), Color(0.38, 0.66, 0.18), Color(0.22, 0.48, 0.14), Color(0.48, 0.70, 0.20)]:
		_leaf.append(WorldKit.plain_mat(c, 0.86))
	_wood = WorldKit.plain_mat(Color(0.50, 0.34, 0.20), 0.88)
	_cloth = WorldKit.plain_mat(Color(0.86, 0.28, 0.18), 0.7)
	_cloud_mat = WorldKit.plain_mat(Color(1.0, 0.98, 0.94, 0.88), 1.0)
	_cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _add_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	_sun_node = sun
	sun.rotation_degrees = Vector3(-58, 32, 0)
	sun.light_color = Color(1.0, 0.93, 0.70)
	sun.light_energy = 1.48
	sun.shadow_enabled = not OS.has_feature("web")
	sun.directional_shadow_max_distance = 90.0 if OS.has_feature("web") else 200.0
	add_child(sun)


func _add_env() -> void:
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	_env_node = env
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var proc := ProceduralSkyMaterial.new()
	proc.sky_top_color = Color(0.16, 0.48, 0.90)
	proc.sky_horizon_color = Color(0.96, 0.84, 0.58)
	proc.ground_bottom_color = Color(0.36, 0.48, 0.22)
	proc.ground_horizon_color = Color(0.74, 0.70, 0.44)
	proc.sun_angle_max = 24.0
	proc.sky_curve = 0.09
	sky.sky_material = proc
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.68
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.16
	e.adjustment_contrast = 1.05
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_density = 0.0046
	e.fog_light_color = Color(0.94, 0.86, 0.66)
	e.fog_aerial_perspective = 0.58
	e.glow_enabled = not OS.has_feature("web")
	e.glow_intensity = 0.14
	env.environment = e
	add_child(env)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-22, -145, 0)
	fill.light_color = Color(0.72, 0.82, 1.0)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	add_child(fill)


func _add_ground() -> void:
	var ground := MeshInstance3D.new()
	var box := PlaneMesh.new()
	box.size = Vector2(FIELD_LEN + 80.0, FIELD_HALF_W * 2.0 + 40.0)
	box.subdivide_width = 8
	box.subdivide_depth = 4
	ground.mesh = box
	ground.position = Vector3(FIELD_LEN * 0.5 - 20.0, 0.0, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground.gdshader") as Shader
	ground.material_override = mat
	add_child(ground)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(FIELD_LEN + 80.0, 0.2, FIELD_HALF_W * 2.0 + 40.0)
	col.shape = shape
	col.position.y = -0.1
	body.position = ground.position
	body.add_child(col)
	add_child(body)


func _add_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 10:
		var sph := WorldKit.sphere(rng.randf_range(6.0, 11.0), rng.randf_range(3.2, 5.4))
		var pos := Vector3(rng.randf_range(20.0, 280.0), rng.randf_range(28.0, 42.0), rng.randf_range(-48.0, 48.0))
		WorldKit.add_mesh(self, sph, pos, _cloud_mat)


func _add_markers() -> void:
	var d := 10
	while d <= 300:
		_post(float(d), -5.8, "%d m" % d)
		_post(float(d), 5.8, "")
		d += 10 if d < 100 else 25
	WorldKit.add_label3d(self, "投掷线  0 m", 48, Vector3(-0.4, 0.42, -2.6), Color(0.96, 0.92, 0.78))


func _post(x: float, z: float, label: String) -> void:
	WorldKit.add_mesh(self, WorldKit.cylinder(0.04, 0.05, 1.25), Vector3(x, 0.625, z), _wood)
	if label != "":
		var lb := WorldKit.add_label3d(self, label, 42, Vector3(x, 1.42, z), Color(1.0, 0.96, 0.86))
		lb.outline_modulate = Color(0.12, 0.10, 0.06)
		lb.outline_size = 8


func _add_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 36:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := rng.randf_range(-10.0, 320.0)
		var z := side * rng.randf_range(15.0, 34.0)
		_tree(Vector3(x, 0.0, z), rng.randf_range(2.6, 5.2), rng)
	for j in 10:
		_bush(Vector3(rng.randf_range(-4.0, 14.0), 0.0, rng.randf_range(6.5, 12.0) * (1.0 if j % 2 == 0 else -1.0)), rng)


func _tree(pos: Vector3, h: float, rng: RandomNumberGenerator) -> void:
	var cyl := WorldKit.cylinder(0.07, 0.16, h * 0.48)
	WorldKit.add_mesh(self, cyl, pos + Vector3(0, cyl.height * 0.5, 0), _bark)
	var leaf_mat := _leaf[rng.randi() % _leaf.size()]
	for k in 4:
		var s := 1.0 if k == 0 else rng.randf_range(0.55, 0.82)
		var crown_pos := pos + Vector3(
			rng.randf_range(-0.28, 0.28),
			h * (0.52 + float(k) * 0.10),
			rng.randf_range(-0.24, 0.24)
		)
		WorldKit.add_mesh(self, WorldKit.sphere(h * 0.28 * s, h * 0.40 * s), crown_pos, leaf_mat)


func _bush(pos: Vector3, rng: RandomNumberGenerator) -> void:
	for k in 3:
		var sph := WorldKit.sphere(rng.randf_range(0.22, 0.40), rng.randf_range(0.30, 0.52))
		var bush_pos := pos + Vector3(rng.randf_range(-0.18, 0.18), sph.height * 0.38, rng.randf_range(-0.16, 0.16))
		WorldKit.add_mesh(self, sph, bush_pos, _leaf[rng.randi() % _leaf.size()])


func _add_fence() -> void:
	for side in [-1.0, 1.0]:
		var z: float = side * 12.4
		for i in 22:
			var x := -2.0 + float(i) * 4.0
			WorldKit.add_mesh(self, WorldKit.cylinder(0.04, 0.05, 1.05), Vector3(x, 0.52, z), _wood)
		for y in [0.38, 0.78]:
			WorldKit.add_mesh(self, WorldKit.box(Vector3(86.0, 0.05, 0.04)), Vector3(40.0, y, z), _wood)


func _add_benches() -> void:
	for i in 4:
		var side := -1.0 if i < 2 else 1.0
		var x := 3.0 + float(i % 2) * 5.5
		_bench(Vector3(x, 0.0, side * 8.2))


func _bench(pos: Vector3) -> void:
	WorldKit.add_mesh(self, WorldKit.box(Vector3(1.6, 0.08, 0.42)), pos + Vector3(0, 0.42, 0), _wood)
	WorldKit.add_mesh(self, WorldKit.box(Vector3(1.6, 0.42, 0.06)), pos + Vector3(0, 0.68, -0.18 if pos.z < 0.0 else 0.18), _wood)


func _add_pad() -> void:
	WorldKit.add_mesh(self, WorldKit.box(Vector3(3.2, 0.08, 2.1)), Vector3(0.0, 0.04, 0.0), WorldKit.plain_mat(Color(0.62, 0.46, 0.28), 0.7))
	WorldKit.add_mesh(self, WorldKit.box(Vector3(0.08, 0.02, 2.0)), Vector3(0.0, 0.09, 0.0), WorldKit.plain_mat(Color(0.96, 0.93, 0.82), 1.0))


func _add_windsock() -> void:
	var metal := WorldKit.plain_mat(Color(0.58, 0.58, 0.55), 0.45, 0.35)
	WorldKit.add_mesh(self, WorldKit.cylinder(0.028, 0.04, 3.4), Vector3(-1.8, 1.7, 3.6), metal)
	WorldKit.add_mesh(self, WorldKit.cylinder(0.04, 0.18, 0.72), Vector3(-1.8, 3.15, 3.6), _cloth, "WindSock")


func _add_flags() -> void:
	for x in [25.0, 50.0, 75.0, 100.0]:
		for side in [-1.0, 1.0]:
			WorldKit.add_mesh(self, WorldKit.cylinder(0.03, 0.035, 2.4), Vector3(x, 1.2, side * 7.2), _wood)
			var fm := WorldKit.plain_mat(Color(0.18, 0.42, 0.78) if int(x) % 50 == 0 else Color(0.86, 0.32, 0.16), 1.0)
			WorldKit.add_mesh(self, WorldKit.box(Vector3(0.72, 0.42, 0.02)), Vector3(x + 0.36, 2.15, side * 7.2), fm)


func _add_horizon_hills() -> void:
	for i in 8:
		var sph := WorldKit.sphere(22.0 + float(i) * 5.0, 11.0 + float(i) * 1.4)
		var pos := Vector3(40.0 + i * 42.0, -3.2, 54.0 if i % 2 == 0 else -58.0)
		var mat := WorldKit.plain_mat(Color(0.34, 0.52, 0.24).lerp(Color(0.46, 0.60, 0.28), float(i) / 8.0), 0.95)
		var hill := WorldKit.add_mesh(self, sph, pos, mat)
		hill.scale = Vector3(1.6, 0.55, 1.15)
