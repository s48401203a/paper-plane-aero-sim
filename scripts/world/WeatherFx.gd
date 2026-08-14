class_name WeatherFx
extends Node3D
## 室外天气视觉：雨丝、热尘、天空/阳光。室内不启用粒子。

const _WX := preload("res://scripts/world/WeatherKit.gd")

var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _rain: CPUParticles3D
var _dust: CPUParticles3D
var _indoor := false


func setup(env: WorldEnvironment, sun: DirectionalLight3D, indoor: bool) -> void:
	_env = env
	_sun = sun
	_indoor = indoor
	if not indoor:
		_rain = _make_rain()
		add_child(_rain)
		_dust = _make_dust()
		add_child(_dust)
	apply(_WX.Kind.CLEAR)


func apply(kind: int) -> void:
	if _indoor:
		return
	var s: Dictionary = _WX.sky(kind)
	if _env and _env.environment:
		var e := _env.environment
		var sky: Sky = e.sky
		if sky and sky.sky_material is ProceduralSkyMaterial:
			var proc: ProceduralSkyMaterial = sky.sky_material
			proc.sky_top_color = s["top"]
			proc.sky_horizon_color = s["horizon"]
			proc.ground_horizon_color = s["horizon"]
			proc.ground_bottom_color = s["ground"]
		e.fog_light_color = s["fog"]
		e.fog_density = float(s["fog_d"])
		e.adjustment_saturation = float(s["sat"])
	if _sun:
		_sun.light_color = s["sun"]
		_sun.light_energy = float(s["sun_e"])
	if _rain:
		_rain.emitting = kind == _WX.Kind.RAIN
	if _dust:
		_dust.emitting = kind == _WX.Kind.THERMAL


func _make_rain() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Rain"
	p.emitting = false
	p.amount = 260
	p.lifetime = 1.35
	p.preprocess = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(48.0, 0.4, 16.0)
	p.direction = Vector3(0.18, -1.0, 0.04)
	p.spread = 3.0
	p.gravity = Vector3(0.0, -26.0, 0.0)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 16.0
	p.position = Vector3(28.0, 16.0, 0.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.012, 0.22, 0.012)
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.72, 0.80, 0.88, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = mat
	return p


func _make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.emitting = false
	p.amount = 80
	p.lifetime = 4.5
	p.preprocess = 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(30.0, 0.2, 8.0)
	p.direction = Vector3(0.05, 1.0, 0.0)
	p.spread = 18.0
	p.gravity = Vector3(0.0, 0.35, 0.0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.position = Vector3(22.0, 0.4, 0.0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.78, 0.42, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.material_override = mat
	return p
