extends SceneTree
## 打印推荐出手下的航迹采样：高度 / 空速 / 迎角 / 升阻 / 姿态。


func _init() -> void:
	var planes := FoldLibrary.load_all()
	for id in ["suzanne", "wide_glider", "sailplane", "classic_dart"]:
		_dump(planes, id)
	quit(0)


func _dump(planes: Array[Dictionary], id: String) -> void:
	var plane := FoldLibrary.find_id(planes, id)
	if plane.is_empty():
		print("MISSING ", id)
		return
	var rec: Dictionary = plane.get("throw", {})
	var speed := float(rec.get("speed_ms", 6.0))
	var pitch_deg := float(rec.get("pitch_deg", 12.0))
	var integ := FlightIntegrator.new()
	var st := FlightState.new()
	var pitch := deg_to_rad(pitch_deg)
	st.pos = Vector3(0, 1.55, 0)
	st.origin = st.pos
	st.vel = Vector3(cos(pitch) * speed, sin(pitch) * speed, 0.0)
	var x := st.vel.normalized()
	var z := x.cross(Vector3.UP).normalized()
	var y := z.cross(x).normalized()
	st.basis = Basis(x, y, z).rotated(z, deg_to_rad(ThrowController.LAUNCH_ALPHA_DEG)).orthonormalized()
	st.flying = true
	print("==== %s  v=%.2f pitch=%.1f  area=%.4f span=%.3f ====" % [
		id, speed, pitch_deg, float(plane.get("area_m2", 0)), float(plane.get("span_m", 0))
	])
	print("t     x      y     tas    a_deg   ld    cl     path_deg  roll")
	var t := 0.0
	var dt := 1.0 / 120.0
	var next_print := 0.0
	while t < 16.0 and st.flying:
		if t + 1e-6 >= next_print:
			var tas := st.vel.length()
			var path := rad_to_deg(atan2(st.vel.y, st.vel.x))
			var fwd: Vector3 = st.basis.x
			var _nose := rad_to_deg(atan2(fwd.y, fwd.x))
			var roll := rad_to_deg(asin(clampf(st.basis.y.z, -1.0, 1.0)))
			print("%4.2f  %6.2f %5.2f  %5.2f  %6.1f  %5.1f  %5.2f  %7.1f  %5.1f" % [
				st.time, st.pos.x, st.pos.y, tas, rad_to_deg(st.last_alpha),
				st.last_ld, st.last_cl, path, roll
			])
			next_print += 0.35
		integ.step(st, plane, Vector3.ZERO, dt)
		t += dt
	print("END  dist=%.2f t=%.2f maxH=%.2f land=%s alpha=%.1f tas=%.2f" % [
		st.ground_distance(), st.time, st.max_alt, str(st.landed),
		rad_to_deg(st.last_alpha), st.last_airspeed
	])
	print("")
