class_name AeroMath
extends Object
## 低雷诺数纸飞机气动：迎角/侧滑、升阻极线、失速、地效。

const RHO_SL := 1.225
const G := 9.80665


static func aspect_ratio(span_m: float, area_m2: float) -> float:
	if area_m2 <= 1e-8:
		return 1.0
	return (span_m * span_m) / area_m2


static func helmbold_cla(ar: float) -> float:
	## 低展弦比升力线斜率 (1/rad)
	return TAU * ar / (ar + 2.0)


static func induced_drag_k(ar: float, e: float) -> float:
	return 1.0 / (PI * maxf(e, 0.2) * maxf(ar, 0.12))


static func inertia_diag(mass_kg: float, span_m: float, length_m: float) -> Vector3:
	# 体轴：I.x 滚转(展向)、I.y 偏航、I.z 俯仰(纵向)
	var ixx := mass_kg * (span_m * span_m) / 12.0
	var iyy := mass_kg * (span_m * span_m + length_m * length_m) / 12.0
	var izz := mass_kg * (length_m * length_m) / 12.0
	return Vector3(maxf(ixx, 2.0e-7), maxf(iyy, 2.0e-7), maxf(izz, 2.0e-7))


static func stall_alpha_rad(p: Dictionary) -> float:
	return deg_to_rad(float(p.get("alpha_stall_deg", 12.0)))


static func velocity_basis(vel: Vector3) -> Basis:
	## 由速度方向构造机体基：+X 沿速度，+Y 上，+Z 右。
	var x := vel.normalized() if vel.length() > 0.05 else Vector3.RIGHT
	var z := x.cross(Vector3.UP)
	if z.length() < 0.05:
		z = Vector3.FORWARD
	z = z.normalized()
	var y := z.cross(x).normalized()
	return Basis(x, y, z)


static func launch_basis(vel: Vector3, alpha_deg: float, bank_deg := 0.0) -> Basis:
	## 出手姿态：速度基再抬迎角、压坡度。
	var b := velocity_basis(vel)
	var x := b.x
	var z := b.z
	b = b.rotated(z, deg_to_rad(alpha_deg))
	if absf(bank_deg) > 1e-6:
		b = b.rotated(x, deg_to_rad(bank_deg))
	return b.orthonormalized()


static func aero_angles(v_body: Vector3) -> Vector2:
	## 返回 (alpha, beta)，弧度。机体 +X 机头，+Y 上，+Z 右。
	var alpha := atan2(-v_body.y, v_body.x)
	var horiz := sqrt(v_body.x * v_body.x + v_body.y * v_body.y)
	var beta := atan2(v_body.z, maxf(horiz, 1e-5))
	return Vector2(alpha, beta)


static func lift_coefficient(alpha: float, p: Dictionary) -> float:
	var cl0 := float(p.get("cl0", 0.05))
	var cla := float(p.get("cla_per_rad", 2.4))
	var cl_max := float(p.get("cl_max", 0.8))
	var a_stall := stall_alpha_rad(p)
	var cl_lin := cl0 + cla * alpha
	var sgn := signf(alpha) if absf(alpha) > 1e-6 else 1.0
	if absf(alpha) <= a_stall:
		return clampf(cl_lin, -cl_max, cl_max)
	# 纸飞机低雷诺数失速很“软”：过失速仍保留可用升力，禁止 50° 时升力塌成砖头。
	var cl_onset := clampf(cl0 + cla * a_stall, -cl_max, cl_max)
	var t := clampf((absf(alpha) - a_stall) / deg_to_rad(32.0), 0.0, 1.0)
	var cl_deep := 0.48 * cl_max * sin(2.0 * absf(alpha))
	cl_deep = maxf(cl_deep, 0.20 * cl_max)
	var cl := lerpf(cl_onset, cl_deep, t * t * (3.0 - 2.0 * t))
	return cl * sgn


static func drag_coefficient(alpha: float, cl: float, p: Dictionary, ar: float) -> float:
	var cd0 := float(p.get("cd0", 0.05))
	var e := float(p.get("oswald_e", 0.65))
	var k := induced_drag_k(ar, e)
	var cd := cd0 + k * cl * cl
	var a_stall := stall_alpha_rad(p)
	if absf(alpha) > a_stall:
		var extra := 0.55 * sin(alpha) * sin(alpha)
		cd += extra * clampf((absf(alpha) - a_stall) / 0.55, 0.0, 1.0)
	return maxf(cd, 0.012)


static func pitch_cm(alpha: float, q_rate: float, airspeed: float, p: Dictionary, mac: float) -> float:
	var cm0 := float(p.get("cm0", 0.03))
	var cma := float(p.get("cma_per_rad", -0.3))
	var cmq := float(p.get("cmq", -8.0))
	var hat_c := mac / (2.0 * maxf(airspeed, 0.55))
	var cm := cm0 + cma * alpha + cmq * q_rate * hat_c
	var a_stall := stall_alpha_rad(p)
	# 大迎角额外低头：让机头跟上轨迹，避免顶点失速后 α 飙到 50°+
	if absf(alpha) > a_stall:
		var excess := absf(alpha) - a_stall
		cm -= signf(alpha) * (0.62 * excess + 0.40 * excess * excess)
	elif absf(alpha) > deg_to_rad(8.0):
		cm -= 0.12 * sin(alpha)
	# 低动压时纸飞机惯量极小，仍能对风标定向
	if airspeed < 2.8:
		cm *= lerpf(2.35, 1.0, clampf(airspeed / 2.8, 0.0, 1.0))
	return cm


static func ground_effect(height_m: float, span_m: float) -> float:
	## 返回诱导阻力缩放（<1 表示地效减阻），并顺带提高有效升力由调用方处理。
	if span_m <= 1e-4:
		return 1.0
	var h_b := height_m / span_m
	if h_b >= 1.2:
		return 1.0
	return clampf(0.45 + 0.55 * h_b / 1.2, 0.45, 1.0)


static func aim_basis(yaw_deg: float, pitch_deg: float) -> Basis:
	## 与投掷控制器同一约定：yaw=-90 朝 +X，正 pitch 向上。
	var b := Basis.IDENTITY
	b = b.rotated(Vector3.UP, deg_to_rad(yaw_deg))
	b = b.rotated(b.x, deg_to_rad(pitch_deg))
	return b.orthonormalized()


static func ld_ratio(cl: float, cd: float) -> float:
	if absf(cd) < 1e-6:
		return 0.0
	return cl / cd
