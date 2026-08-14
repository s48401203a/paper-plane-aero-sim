class_name FlightIntegrator
extends RefCounted
## 6DOF 刚体：重力 + 气动力/力矩。体轴 +X 前 +Y 上 +Z 右。

const RHO := AeroMath.RHO_SL
const GRAVITY := Vector3(0.0, -AeroMath.G, 0.0)
const GROUND_Y := 0.0


func step(state: FlightState, plane: Dictionary, wind: Vector3, dt: float) -> void:
	if not state.flying or dt <= 0.0:
		return
	var sub := 4
	var h := dt / float(sub)
	for _i in sub:
		_substep(state, plane, wind, h)
		if not state.flying:
			break


func _substep(state: FlightState, plane: Dictionary, wind: Vector3, dt: float) -> void:
	var mass := maxf(float(plane.get("mass_g", 4.99)) * 0.001 * float(plane.get("wx_mass", 1.0)), 0.0004)
	var span := float(plane.get("span_m", 0.16))
	var length := float(plane.get("length_m", 0.18))
	var area := maxf(float(plane.get("area_m2", 0.016)), 1e-4)
	var mac := float(plane.get("mac_m", length * 0.4))
	var aero: Dictionary = plane.get("aero", {})
	var I := AeroMath.inertia_diag(mass, span, length)
	var I_inv := Vector3(1.0 / I.x, 1.0 / I.y, 1.0 / I.z)

	var v_rel := state.vel - wind
	var airspeed := v_rel.length()
	state.last_airspeed = airspeed

	var force := GRAVITY * mass
	var torque := Vector3.ZERO

	if airspeed > 0.25:
		var v_body: Vector3 = state.basis.inverse() * v_rel
		var ab: Vector2 = AeroMath.aero_angles(v_body)
		var alpha := ab.x
		var beta := ab.y
		state.last_alpha = alpha
		state.last_beta = beta
		var ar := AeroMath.aspect_ratio(span, area)
		var cl := AeroMath.lift_coefficient(alpha, aero)
		var cd := AeroMath.drag_coefficient(alpha, cl, aero, ar)
		var ge := AeroMath.ground_effect(maxf(state.pos.y, 0.0), span)
		cd = cd0_keep(cd, ge)
		cl *= lerpf(1.12, 1.0, ge)
		# 略增升、略减阻：让配平段能滑，而不是靠过大升力拉出失速爬升
		cl *= float(aero.get("lift_scale", 1.15)) * float(plane.get("wx_cl", 1.0))
		cd *= float(aero.get("cd_scale", 0.60)) * float(plane.get("wx_cd", 1.0))
		var cy := float(aero.get("cyb_per_rad", -0.3)) * beta
		var rho := RHO * float(plane.get("wx_rho", 1.0))
		var q := 0.5 * rho * airspeed * airspeed
		state.last_q = q
		state.last_cl = cl
		state.last_cd = cd
		state.last_ld = AeroMath.ld_ratio(cl, cd)

		var v_hat := v_rel / airspeed
		var span_w: Vector3 = state.basis.z
		var lift_dir := span_w.cross(v_hat)
		if lift_dir.length_squared() < 1e-8:
			lift_dir = state.basis.y
		else:
			lift_dir = lift_dir.normalized()
		if lift_dir.dot(state.basis.y) < 0.0:
			lift_dir = -lift_dir

		force += lift_dir * (q * area * cl)
		force += -v_hat * (q * area * cd)
		# Cy_β<0：正侧滑产生指向 -Z 的恢复力
		force += state.basis.z * (q * area * cy)

		# 体轴：p=滚转(ωx) q=俯仰(ωz) r=偏航(ωy)
		var p_rate := state.omega.x
		var q_rate := state.omega.z
		var r_rate := state.omega.y
		var hat_b := span / (2.0 * airspeed)
		var cm := AeroMath.pitch_cm(alpha, q_rate, airspeed, aero, mac)
		var cll := float(aero.get("clb_per_rad", -0.08)) * 0.55 * beta + float(aero.get("clp", -0.35)) * 2.2 * p_rate * hat_b
		var cn := float(aero.get("cnb_per_rad", 0.1)) * beta + float(aero.get("cnr", -0.18)) * 1.8 * r_rate * hat_b
		cn += float(aero.get("rudder_bias", 0.0))
		var q_s := q * area
		torque.x = cll * q_s * span
		torque.y = cn * q_s * span
		torque.z = cm * q_s * mac
		# 上反/摆式回复：把机翼扶平，抑制高速下的螺旋模态
		torque.x -= 0.28 * state.basis.y.z * q_s * span

		var mode := str(plane.get("mode", ""))
		if mode == "tumble":
			torque.x += 0.00008 * sign_or(state.omega.x, 1.0)
			force += Vector3.UP * (0.35 * mass * AeroMath.G) * clampf(airspeed / 3.0, 0.0, 1.0)
	else:
		state.last_cl = 0.0
		state.last_cd = 0.0
		state.last_ld = 0.0

	var acc := force / mass
	state.vel += acc * dt
	var step_vec := state.vel * dt
	state.pos += step_vec
	state.path_length += step_vec.length()
	state.time += dt
	state.max_alt = maxf(state.max_alt, state.pos.y)
	state.max_speed = maxf(state.max_speed, state.vel.length())

	var omega_dot := Vector3(
		I_inv.x * (torque.x - (I.z - I.y) * state.omega.y * state.omega.z),
		I_inv.y * (torque.y - (I.x - I.z) * state.omega.z * state.omega.x),
		I_inv.z * (torque.z - (I.y - I.x) * state.omega.x * state.omega.y)
	)
	state.omega += omega_dot * dt
	state.omega *= 0.999
	var w_world: Vector3 = state.basis * state.omega
	var wlen := w_world.length()
	if wlen > 1e-6:
		state.basis = Basis(w_world / wlen, wlen * dt) * state.basis
		state.basis = state.basis.orthonormalized()

	_collide_ground(state, mass, plane)
	_collide_bounds(state, plane)


func cd0_keep(cd: float, ge: float) -> float:
	## 地效只缩小诱导阻力近似项：按比例把总阻往零升阻靠。
	return lerpf(cd * 0.72, cd, ge)


func sign_or(v: float, fallback: float) -> float:
	if absf(v) < 1e-4:
		return fallback
	return signf(v)


func _collide_ground(state: FlightState, _mass: float, plane: Dictionary) -> void:
	var half_h := maxf(float(plane.get("thickness_m", 0.001)), 0.004)
	if state.pos.y < GROUND_Y + half_h:
		state.pos.y = GROUND_Y + half_h
		if state.vel.y < 0.0:
			var impact := -state.vel.y
			state.vel.y = 0.0
			state.vel.x *= 0.55
			state.vel.z *= 0.55
			state.omega *= 0.35
			if impact < 0.8 and state.vel.length() < 1.4:
				state.vel = Vector3.ZERO
				state.omega = Vector3.ZERO
				state.flying = false
				state.landed = true
			elif state.vel.length() < 0.55:
				state.vel = Vector3.ZERO
				state.omega = Vector3.ZERO
				state.flying = false
				state.landed = true


func _collide_bounds(state: FlightState, plane: Dictionary) -> void:
	var y_max := float(plane.get("y_max", 0.0))
	if y_max > 2.0 and state.pos.y > y_max:
		state.pos.y = y_max
		state.vel.y = minf(state.vel.y, 0.0)
		state.omega *= 0.7
	var z_max := float(plane.get("z_max", 0.0))
	if z_max > 1.0 and absf(state.pos.z) > z_max:
		state.pos.z = signf(state.pos.z) * z_max
		state.vel.z *= -0.22
		state.omega.x *= 0.5
	var x_max := float(plane.get("x_max", 0.0))
	if x_max > 2.0 and state.pos.x > x_max:
		state.pos.x = x_max
		state.vel.x = minf(state.vel.x * -0.12, 0.0)
		if state.vel.length() < 2.6:
			state.vel = Vector3.ZERO
			state.omega = Vector3.ZERO
			state.flying = false
			state.landed = true
	var x_min := float(plane.get("x_min", -999.0))
	if state.pos.x < x_min:
		state.pos.x = x_min
		state.vel.x = maxf(state.vel.x, 0.0)
