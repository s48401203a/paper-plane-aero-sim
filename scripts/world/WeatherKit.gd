class_name WeatherKit
extends Object
## 天气预设：同时改风场和气动环境，方便对比飞行姿态。

enum Kind { CLEAR, BREEZE, CROSSWIND, GUSTY, RAIN, THERMAL }


static func count() -> int:
	return 6


static func label(kind: int) -> String:
	match kind:
		Kind.CLEAR:
			return "晴朗"
		Kind.BREEZE:
			return "轻风"
		Kind.CROSSWIND:
			return "侧风"
		Kind.GUSTY:
			return "阵风"
		Kind.RAIN:
			return "降雨"
		Kind.THERMAL:
			return "热气流"
	return "晴朗"


static func hint(kind: int, indoor: bool) -> String:
	if indoor:
		return "室内静风 · 比赛馆条件（无阵风、无侧滑）"
	match kind:
		Kind.CLEAR:
			return "室外晴空，几乎无风，适合看本机配平"
		Kind.BREEZE:
			return "沿跑道约 1.6 m/s 顺风，滑得更远、更飘"
		Kind.CROSSWIND:
			return "右侧风，机翼会侧滑、滚转，观察扶平"
		Kind.GUSTY:
			return "阵风乱流，轨迹会抖，容易提前失速"
		Kind.RAIN:
			return "纸吸湿变重、阻力变大，下沉更快"
		Kind.THERMAL:
			return "地面热泡上升，经过热柱会突然抬升"
	return ""


static func aero(kind: int, indoor: bool) -> Dictionary:
	if indoor:
		return {"rho": 1.0, "mass": 1.0, "cd": 1.0, "cl": 1.0, "thermal": 0.0}
	match kind:
		Kind.RAIN:
			return {"rho": 1.035, "mass": 1.28, "cd": 1.22, "cl": 0.90, "thermal": 0.0}
		Kind.THERMAL:
			return {"rho": 0.97, "mass": 1.0, "cd": 0.98, "cl": 1.04, "thermal": 1.35}
		Kind.GUSTY:
			return {"rho": 1.0, "mass": 1.0, "cd": 1.06, "cl": 0.98, "thermal": 0.0}
	return {"rho": 1.0, "mass": 1.0, "cd": 1.0, "cl": 1.0, "thermal": 0.0}


static func mean_wind(kind: int, indoor: bool) -> Vector3:
	if indoor:
		return Vector3.ZERO
	match kind:
		Kind.CLEAR:
			return Vector3(0.22, 0.0, 0.0)
		Kind.BREEZE:
			return Vector3(1.65, 0.0, 0.0)
		Kind.CROSSWIND:
			return Vector3(0.25, 0.0, 1.75)
		Kind.GUSTY:
			return Vector3(0.85, 0.0, 0.35)
		Kind.RAIN:
			return Vector3(0.55, 0.0, 0.18)
		Kind.THERMAL:
			return Vector3(0.35, 0.0, 0.0)
	return Vector3(0.22, 0.0, 0.0)


static func sample_wind(kind: int, indoor: bool, pos: Vector3, t: float) -> Vector3:
	if indoor:
		return Vector3.ZERO
	var w := mean_wind(kind, false)
	if kind == Kind.GUSTY:
		w.x += 1.55 * sin(t * 2.3 + pos.x * 0.08)
		w.z += 1.15 * sin(t * 1.7 + pos.z * 0.15 + 1.2)
		w.y += 0.22 * sin(t * 3.1 + pos.x * 0.2)
	elif kind == Kind.BREEZE:
		w.x += 0.28 * sin(t * 0.9)
	elif kind == Kind.CROSSWIND:
		w.z += 0.35 * sin(t * 1.4 + pos.x * 0.05)
	elif kind == Kind.THERMAL:
		var cell := sin(pos.x * 0.13 + t * 0.35) * sin(pos.z * 0.21 + 0.4)
		var up := 1.15 * maxf(cell, 0.0)
		if pos.y < 9.0:
			w.y += up * (1.0 - clampf(pos.y / 9.0, 0.0, 1.0))
	elif kind == Kind.RAIN:
		w.x += 0.2 * sin(t * 1.6)
		w.y -= 0.08
	return w


static func sky(kind: int) -> Dictionary:
	match kind:
		Kind.RAIN:
			return {
				"top": Color(0.28, 0.34, 0.40),
				"horizon": Color(0.55, 0.58, 0.60),
				"ground": Color(0.28, 0.32, 0.22),
				"fog": Color(0.62, 0.66, 0.68),
				"fog_d": 0.012,
				"sun": Color(0.72, 0.76, 0.80),
				"sun_e": 0.55,
				"sat": 0.82,
			}
		Kind.THERMAL:
			return {
				"top": Color(0.22, 0.48, 0.88),
				"horizon": Color(1.0, 0.78, 0.42),
				"ground": Color(0.48, 0.42, 0.22),
				"fog": Color(1.0, 0.78, 0.48),
				"fog_d": 0.0075,
				"sun": Color(1.0, 0.82, 0.48),
				"sun_e": 1.75,
				"sat": 1.28,
			}
		Kind.GUSTY:
			return {
				"top": Color(0.32, 0.50, 0.78),
				"horizon": Color(0.82, 0.80, 0.72),
				"ground": Color(0.38, 0.44, 0.24),
				"fog": Color(0.78, 0.80, 0.76),
				"fog_d": 0.007,
				"sun": Color(0.95, 0.92, 0.80),
				"sun_e": 1.15,
				"sat": 1.05,
			}
		Kind.CROSSWIND:
			return {
				"top": Color(0.20, 0.50, 0.90),
				"horizon": Color(0.90, 0.84, 0.62),
				"ground": Color(0.40, 0.50, 0.22),
				"fog": Color(0.90, 0.86, 0.68),
				"fog_d": 0.0055,
				"sun": Color(1.0, 0.93, 0.70),
				"sun_e": 1.4,
				"sat": 1.15,
			}
		Kind.BREEZE:
			return {
				"top": Color(0.20, 0.54, 0.92),
				"horizon": Color(0.96, 0.88, 0.62),
				"ground": Color(0.42, 0.52, 0.22),
				"fog": Color(0.94, 0.88, 0.66),
				"fog_d": 0.0052,
				"sun": Color(1.0, 0.94, 0.70),
				"sun_e": 1.5,
				"sat": 1.18,
			}
	return {
		"top": Color(0.18, 0.52, 0.92),
		"horizon": Color(0.98, 0.86, 0.58),
		"ground": Color(0.42, 0.52, 0.22),
		"fog": Color(0.96, 0.86, 0.62),
		"fog_d": 0.0058,
		"sun": Color(1.0, 0.93, 0.68),
		"sun_e": 1.55,
		"sat": 1.22,
	}
