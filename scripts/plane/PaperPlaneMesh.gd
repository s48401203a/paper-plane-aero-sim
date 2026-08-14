class_name PaperPlaneMesh
extends Node3D
## 按折法做可辨认的折纸飞机：V 形机身 + 整块翼面 + 纸厚。气动仍用真尺。

const VIEW_LEN := 0.62
const PAPER_T := 0.007

var _mesh_inst: MeshInstance3D
var _crease: MeshInstance3D
var _tag: Label3D
var _paper_mat: ShaderMaterial
var _crease_mat: StandardMaterial3D


func _ready() -> void:
	_mesh_inst = MeshInstance3D.new()
	_crease = MeshInstance3D.new()
	_tag = Label3D.new()
	_tag.visible = false
	add_child(_mesh_inst)
	add_child(_crease)
	add_child(_tag)
	var sh := load("res://shaders/paper.gdshader") as Shader
	_paper_mat = ShaderMaterial.new()
	_paper_mat.shader = sh
	_crease_mat = StandardMaterial3D.new()
	_crease_mat.albedo_color = Color(0.42, 0.36, 0.28)
	_crease_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_crease_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


func rebuild(plane: Dictionary) -> void:
	if _mesh_inst == null:
		return
	scale = Vector3.ONE
	var vis: Dictionary = plane.get("visual", {})
	var paper := Color(str(vis.get("paper", "#f4efe3")))
	if _paper_mat != null:
		_paper_mat.set_shader_parameter("paper_color", paper)
	var id := str(plane.get("id", ""))
	var real_span := maxf(float(plane.get("span_m", 0.16)), 0.08)
	var real_len := maxf(float(plane.get("length_m", 0.18)), 0.08)
	var span := VIEW_LEN * clampf(real_span / real_len, 0.62, 1.85)
	var length := VIEW_LEN
	var dih := deg_to_rad(clampf(float(plane.get("dihedral_deg", 10.0)), 6.0, 22.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"classic_dart":
			_build_dart(st, span, length, dih, 0.94)
		"nakamura_lock":
			_build_nakamura(st, span, length, dih)
		"nakamura_jet":
			_build_dart(st, span * 0.92, length, dih, 1.0)
		"suzanne", "dc03":
			_build_suzanne(st, span, length, dih)
		"wide_glider":
			_build_glider(st, span, length, dih, 0.0)
		"sailplane":
			_build_glider(st, span * 1.08, length * 0.92, dih, 0.18)
		"swallow", "kingfisher":
			_build_swallow(st, span, length, dih)
		"canard":
			_build_canard(st, span, length, dih)
		"stealth":
			_build_stealth(st, span, length)
		"arrow":
			_build_dart(st, span * 0.82, length * 1.06, dih, 1.0)
		"harrier":
			_build_harrier(st, span, length, dih)
		"concorde":
			_build_delta(st, span, length, dih)
		"boomerang":
			_build_glider(st, span, length, deg_to_rad(18.0), 0.0)
		"hammer":
			_build_hammer(st, span, length, dih)
		"shuttle":
			_build_shuttle(st, span, length)
		"fighter":
			_build_fighter(st, span, length, dih)
		"tube":
			_build_tube(st, length, span)
		"ring_wing":
			_build_ring(st, span)
		"tumblewing":
			_build_tumble(st, span, length)
		_:
			_build_dart(st, span, length, dih, 0.7)
	st.generate_normals()
	_mesh_inst.mesh = st.commit()
	_mesh_inst.material_override = _paper_mat
	_crease.mesh = _make_creases(id, span, length)
	_crease.material_override = _crease_mat
	_tag.text = str(plane.get("name_zh", id))


func show_tag(_on: bool) -> void:
	if _tag:
		_tag.visible = false


func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_uv(Vector2(a.x * 4.0, a.z * 4.0))
	st.add_vertex(a)
	st.set_color(col)
	st.set_uv(Vector2(b.x * 4.0, b.z * 4.0))
	st.add_vertex(b)
	st.set_color(col)
	st.set_uv(Vector2(c.x * 4.0, c.z * 4.0))
	st.add_vertex(c)


func _sheet_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.y < 0.0:
		n = -n
	var h := n * (PAPER_T * 0.5)
	var top := Color(1.0, 0.98, 0.93)
	var bot := Color(0.68, 0.62, 0.52)
	var edge := Color(0.90, 0.84, 0.70)
	_face(st, a + h, b + h, c + h, top)
	_face(st, a - h, c - h, b - h, bot)
	_face(st, a + h, a - h, b - h, edge)
	_face(st, a + h, b - h, b + h, edge)
	_face(st, b + h, b - h, c - h, edge)
	_face(st, b + h, c - h, c + h, edge)
	_face(st, c + h, c - h, a - h, edge)
	_face(st, c + h, a - h, a + h, edge)


func _sheet_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_sheet_tri(st, a, b, c)
	_sheet_tri(st, a, c, d)


func _lift(p: Vector3, z: float, dih: float) -> Vector3:
	p.y += absf(z) * tan(dih)
	return p


func _keel(st: SurfaceTool, x_n: float, x_t: float, h: float, half: float) -> void:
	# V 形机身：两侧纸墙 + 底缘，侧面能看出“对折出来的机身”
	var n := Vector3(x_n, h * 0.35, 0)
	var t := Vector3(x_t, h * 0.15, 0)
	var nl := Vector3(x_n * 0.72, 0.0, -half)
	var nr := Vector3(x_n * 0.72, 0.0, half)
	var tl := Vector3(x_t, 0.0, -half * 0.85)
	var tr := Vector3(x_t, 0.0, half * 0.85)
	var ridge_n := Vector3(x_n, h, 0)
	var ridge_t := Vector3(x_t + 0.01, h * 0.55, 0)
	_sheet_quad(st, ridge_n, n, nl, Vector3((x_n + x_t) * 0.5, h * 0.7, 0))
	_sheet_quad(st, ridge_n, Vector3((x_n + x_t) * 0.5, h * 0.7, 0), nr, n)
	_sheet_quad(st, ridge_n, ridge_t, tl, nl)
	_sheet_quad(st, ridge_n, nr, tr, ridge_t)
	_sheet_tri(st, ridge_t, tl, t)
	_sheet_tri(st, ridge_t, t, tr)


func _wing(st: SurfaceTool, root_le: Vector3, tip_le: Vector3, tip_te: Vector3, root_te: Vector3) -> void:
	# 沿展向切两段，翼面是纸不是一块大水晶
	var mid_le := root_le.lerp(tip_le, 0.55)
	var mid_te := root_te.lerp(tip_te, 0.55)
	_sheet_quad(st, root_le, mid_le, mid_te, root_te)
	_sheet_quad(st, mid_le, tip_le, tip_te, mid_te)


func _build_suzanne(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	# 钝头 + 中等后掠 + 尾锁：John Collins Suzanne 的辨认特征
	var half := span * 0.52
	var h := 0.048
	_keel(st, length * 0.46, -length * 0.42, h, 0.018)
	var nose := Vector3(length * 0.48, 0.006, 0.0)
	var blunt_l := Vector3(length * 0.30, 0.010, -0.028)
	var blunt_r := Vector3(length * 0.30, 0.010, 0.028)
	_sheet_tri(st, nose, blunt_l, blunt_r)
	var root_le_l := Vector3(length * 0.22, 0.012, -0.022)
	var root_le_r := Vector3(length * 0.22, 0.012, 0.022)
	var tip_l := _lift(Vector3(length * 0.02, 0.002, -half), -half, dih)
	var tip_r := _lift(Vector3(length * 0.02, 0.002, half), half, dih)
	var te_l := _lift(Vector3(-length * 0.46, 0.002, -half * 0.62), -half * 0.62, dih)
	var te_r := _lift(Vector3(-length * 0.46, 0.002, half * 0.62), half * 0.62, dih)
	var root_te_l := Vector3(-length * 0.40, 0.008, -0.016)
	var root_te_r := Vector3(-length * 0.40, 0.008, 0.016)
	_wing(st, root_le_l, tip_l, te_l, root_te_l)
	_wing(st, root_le_r, tip_r, te_r, root_te_r)
	# 尾锁
	var lock := Vector3(-length * 0.50, 0.022, 0.0)
	_sheet_tri(st, root_te_l, lock, Vector3(-length * 0.36, 0.010, 0.0))
	_sheet_tri(st, root_te_r, Vector3(-length * 0.36, 0.010, 0.0), lock)
	# 后缘微上折
	_sheet_tri(st, te_l, Vector3(te_l.x - 0.012, te_l.y + 0.016, te_l.z * 0.9), root_te_l)
	_sheet_tri(st, te_r, root_te_r, Vector3(te_r.x - 0.012, te_r.y + 0.016, te_r.z * 0.9))


func _build_glider(st: SurfaceTool, span: float, length: float, dih: float, taper: float) -> void:
	# 宽翼：短机头、几乎平直的大翼、明显翼梢
	var half := span * 0.58
	var tip_s := half * (1.0 - taper * 0.7)
	_keel(st, length * 0.28, -length * 0.38, 0.034, 0.022)
	var nose := Vector3(length * 0.34, 0.008, 0.0)
	var nl := Vector3(length * 0.16, 0.010, -0.026)
	var nr := Vector3(length * 0.16, 0.010, 0.026)
	_sheet_tri(st, nose, nl, nr)
	var le_l := _lift(Vector3(length * 0.14, 0.004, -half), -half, dih)
	var le_r := _lift(Vector3(length * 0.14, 0.004, half), half, dih)
	var te_l := _lift(Vector3(-length * 0.46, 0.003, -tip_s), -tip_s, dih)
	var te_r := _lift(Vector3(-length * 0.46, 0.003, tip_s), tip_s, dih)
	var root_te_l := Vector3(-length * 0.38, 0.008, -0.020)
	var root_te_r := Vector3(-length * 0.38, 0.008, 0.020)
	_wing(st, nl, le_l, te_l, root_te_l)
	_wing(st, nr, le_r, te_r, root_te_r)
	# 方翼梢
	var cap_l := _lift(Vector3(-length * 0.10, 0.004, -half * 1.02), -half, dih)
	var cap_r := _lift(Vector3(-length * 0.10, 0.004, half * 1.02), half, dih)
	_sheet_tri(st, le_l, cap_l, te_l)
	_sheet_tri(st, le_r, te_r, cap_r)
	# 后缘升降舵
	_sheet_tri(st, te_l, Vector3(te_l.x - 0.014, te_l.y + 0.018, te_l.z * 0.88), root_te_l)
	_sheet_tri(st, te_r, root_te_r, Vector3(te_r.x - 0.014, te_r.y + 0.018, te_r.z * 0.88))


func _build_dart(st: SurfaceTool, span: float, length: float, dih: float, sharp: float) -> void:
	var half := span * 0.46
	_keel(st, length * 0.50, -length * 0.46, 0.042, 0.014)
	var nose := Vector3(length * lerpf(0.46, 0.54, sharp), 0.006, 0.0)
	var root_le_l := Vector3(length * 0.18, 0.010, -0.014)
	var root_le_r := Vector3(length * 0.18, 0.010, 0.014)
	_sheet_tri(st, nose, root_le_l, root_le_r)
	var le := lerpf(0.08, -0.04, sharp)
	var tip_l := _lift(Vector3(le * length, 0.002, -half), -half, dih)
	var tip_r := _lift(Vector3(le * length, 0.002, half), half, dih)
	var te_l := _lift(Vector3(-length * 0.48, 0.002, -half * 0.38), -half * 0.38, dih)
	var te_r := _lift(Vector3(-length * 0.48, 0.002, half * 0.38), half * 0.38, dih)
	var root_te := Vector3(-length * 0.44, 0.008, 0.0)
	_wing(st, root_le_l, tip_l, te_l, Vector3(root_te.x, root_te.y, -0.012))
	_wing(st, root_le_r, tip_r, te_r, Vector3(root_te.x, root_te.y, 0.012))


func _build_nakamura(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	_build_dart(st, span, length, dih, 0.72)
	var tab := Vector3(length * 0.16, 0.020, 0.0)
	_sheet_tri(st, tab, Vector3(length * 0.06, 0.024, -0.016), Vector3(length * 0.06, 0.024, 0.016))


func _build_swallow(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	_build_dart(st, span * 0.98, length, dih, 0.58)
	var fork := length * 0.18
	var tail := -length * 0.46
	var tl := _lift(Vector3(tail - fork, 0.002, -span * 0.18), -span * 0.18, dih)
	var tr := _lift(Vector3(tail - fork, 0.002, span * 0.18), span * 0.18, dih)
	_sheet_tri(st, Vector3(tail + 0.04, 0.010, 0), tl, Vector3(tail, 0.006, -0.01))
	_sheet_tri(st, Vector3(tail + 0.04, 0.010, 0), Vector3(tail, 0.006, 0.01), tr)


func _build_canard(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	var half := span * 0.5
	_keel(st, length * 0.20, -length * 0.42, 0.032, 0.016)
	var nose := Vector3(length * 0.52, 0.008, 0)
	var cspan := half * 0.40
	_sheet_tri(st, nose, Vector3(length * 0.24, 0.010, -cspan), Vector3(length * 0.24, 0.010, cspan))
	var mid := Vector3(length * 0.06, 0.008, 0)
	var le_l := _lift(Vector3(-length * 0.02, 0.002, -half), -half, dih)
	var le_r := _lift(Vector3(-length * 0.02, 0.002, half), half, dih)
	var te_l := _lift(Vector3(-length * 0.48, 0.002, -half * 0.7), -half * 0.7, dih)
	var te_r := _lift(Vector3(-length * 0.48, 0.002, half * 0.7), half * 0.7, dih)
	var tail := Vector3(-length * 0.38, 0.008, 0)
	_wing(st, mid, le_l, te_l, tail)
	_wing(st, mid, le_r, te_r, tail)


func _build_stealth(st: SurfaceTool, span: float, length: float) -> void:
	var half := span * 0.5
	_keel(st, length * 0.30, -length * 0.40, 0.022, 0.012)
	var n := Vector3(length * 0.50, 0.006, 0)
	var wl := Vector3(0.02, 0.004, -half)
	var wr := Vector3(0.02, 0.004, half)
	var tl := Vector3(-length * 0.50, 0.003, -half * 0.30)
	var tr := Vector3(-length * 0.50, 0.003, half * 0.30)
	_sheet_tri(st, n, wl, wr)
	_sheet_quad(st, wl, tl, tr, wr)


func _build_harrier(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	_build_glider(st, span, length, dih, 0.05)
	var te := -length * 0.48
	_sheet_tri(st, Vector3(te + 0.03, 0.004, -span * 0.22), Vector3(te - 0.012, 0.024, -span * 0.16), Vector3(te + 0.01, 0.006, -span * 0.08))
	_sheet_tri(st, Vector3(te + 0.03, 0.004, span * 0.22), Vector3(te + 0.01, 0.006, span * 0.08), Vector3(te - 0.012, 0.024, span * 0.16))


func _build_delta(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	var half := span * 0.5
	_keel(st, length * 0.40, -length * 0.40, 0.028, 0.014)
	var nose := Vector3(length * 0.56, 0.006, 0)
	var tip_l := _lift(Vector3(-length * 0.12, 0.002, -half), -half, dih)
	var tip_r := _lift(Vector3(-length * 0.12, 0.002, half), half, dih)
	var tail := Vector3(-length * 0.46, 0.006, 0)
	_sheet_tri(st, nose, tip_l, tail)
	_sheet_tri(st, nose, tail, tip_r)


func _build_hammer(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	var half := span * 0.5
	_keel(st, length * 0.08, -length * 0.42, 0.030, 0.016)
	var head := Vector3(length * 0.30, 0.014, 0)
	var hl := Vector3(length * 0.10, 0.016, -0.036)
	var hr := Vector3(length * 0.10, 0.016, 0.036)
	_sheet_tri(st, head, hl, hr)
	var hb := Vector3(0.0, 0.010, 0)
	_sheet_quad(st, hl, Vector3(hb.x, 0.010, -0.02), Vector3(hb.x, 0.010, 0.02), hr)
	var le_l := _lift(Vector3(-length * 0.08, 0.002, -half), -half, dih)
	var le_r := _lift(Vector3(-length * 0.08, 0.002, half), half, dih)
	var te_l := _lift(Vector3(-length * 0.48, 0.002, -half * 0.58), -half * 0.58, dih)
	var te_r := _lift(Vector3(-length * 0.48, 0.002, half * 0.58), half * 0.58, dih)
	_wing(st, hb, le_l, te_l, Vector3(-length * 0.38, 0.008, 0))
	_wing(st, hb, le_r, te_r, Vector3(-length * 0.38, 0.008, 0))


func _build_shuttle(st: SurfaceTool, span: float, length: float) -> void:
	var half := span * 0.5
	_keel(st, length * 0.22, -length * 0.42, 0.026, 0.020)
	var nose := Vector3(length * 0.44, 0.008, 0)
	var body_l := Vector3(length * 0.04, 0.014, -0.032)
	var body_r := Vector3(length * 0.04, 0.014, 0.032)
	_sheet_tri(st, nose, body_l, body_r)
	var wing_l := Vector3(-length * 0.06, 0.003, -half)
	var wing_r := Vector3(-length * 0.06, 0.003, half)
	var tail := Vector3(-length * 0.48, 0.006, 0)
	_sheet_tri(st, body_l, wing_l, tail)
	_sheet_tri(st, body_r, tail, wing_r)
	_sheet_tri(st, Vector3(-length * 0.28, 0.004, -0.012), Vector3(-length * 0.48, 0.004, -0.02), Vector3(-length * 0.32, 0.038, -0.016))
	_sheet_tri(st, Vector3(-length * 0.28, 0.004, 0.012), Vector3(-length * 0.32, 0.038, 0.016), Vector3(-length * 0.48, 0.004, 0.02))


func _build_fighter(st: SurfaceTool, span: float, length: float, dih: float) -> void:
	_build_dart(st, span, length, dih, 0.78)
	_sheet_tri(st, Vector3(length * 0.12, 0.010, 0), Vector3(length * 0.00, 0.032, 0), Vector3(-length * 0.04, 0.010, -0.012))
	_sheet_tri(st, Vector3(length * 0.12, 0.010, 0), Vector3(-length * 0.04, 0.010, 0.012), Vector3(length * 0.00, 0.032, 0))
	var tx := -length * 0.42
	_sheet_tri(st, Vector3(tx + 0.04, 0.004, -0.01), Vector3(tx, 0.004, -0.016), Vector3(tx + 0.01, 0.036, -0.012))
	_sheet_tri(st, Vector3(tx + 0.04, 0.004, 0.01), Vector3(tx + 0.01, 0.036, 0.012), Vector3(tx, 0.004, 0.016))


func _build_tube(st: SurfaceTool, length: float, span: float) -> void:
	var r := maxf(span * 0.12, 0.018)
	var segs := 14
	for i in segs:
		var a0 := TAU * float(i) / segs
		var a1 := TAU * float(i + 1) / segs
		var p0 := Vector3(length * 0.45, sin(a0) * r, cos(a0) * r)
		var p1 := Vector3(length * 0.45, sin(a1) * r, cos(a1) * r)
		var q0 := Vector3(-length * 0.45, sin(a0) * r, cos(a0) * r)
		var q1 := Vector3(-length * 0.45, sin(a1) * r, cos(a1) * r)
		_sheet_quad(st, p0, p1, q1, q0)
	var half := span * 0.48
	_sheet_tri(st, Vector3(0.03, 0, 0), Vector3(-0.06, 0, -half), Vector3(-0.1, 0, -half * 0.55))
	_sheet_tri(st, Vector3(0.03, 0, 0), Vector3(-0.1, 0, half * 0.55), Vector3(-0.06, 0, half))


func _build_ring(st: SurfaceTool, span: float) -> void:
	var R := span * 0.36
	var r := span * 0.05
	var segs := 18
	for i in segs:
		var t0 := TAU * float(i) / segs
		var t1 := TAU * float(i + 1) / segs
		for j in 6:
			var u0 := TAU * float(j) / 6.0
			var u1 := TAU * float(j + 1) / 6.0
			var a := _torus(R, r, t0, u0)
			var b := _torus(R, r, t1, u0)
			var c := _torus(R, r, t1, u1)
			var d := _torus(R, r, t0, u1)
			_sheet_quad(st, a, b, c, d)


func _torus(R: float, r: float, t: float, u: float) -> Vector3:
	var cx := cos(t) * R
	var cz := sin(t) * R
	return Vector3(cx + cos(t) * cos(u) * r, sin(u) * r, cz + sin(t) * cos(u) * r)


func _build_tumble(st: SurfaceTool, span: float, length: float) -> void:
	var a := Vector3(length * 0.5, 0, -span * 0.5)
	var b := Vector3(length * 0.5, 0, span * 0.5)
	var c := Vector3(-length * 0.5, 0, span * 0.5)
	var d := Vector3(-length * 0.5, 0, -span * 0.5)
	_sheet_quad(st, a, b, c, d)
	_sheet_tri(st, a, Vector3(length * 0.42, 0.010, -span * 0.35), b)


func _make_creases(id: String, span: float, length: float) -> Mesh:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var y := 0.050
	im.surface_add_vertex(Vector3(length * 0.46, y, 0))
	im.surface_add_vertex(Vector3(-length * 0.40, y * 0.55, 0))
	im.surface_add_vertex(Vector3(length * 0.18, 0.016, -0.02))
	im.surface_add_vertex(Vector3(-length * 0.08, 0.008, -span * 0.48))
	im.surface_add_vertex(Vector3(length * 0.18, 0.016, 0.02))
	im.surface_add_vertex(Vector3(-length * 0.08, 0.008, span * 0.48))
	if id == "swallow" or id == "kingfisher":
		im.surface_add_vertex(Vector3(-length * 0.3, 0.012, 0))
		im.surface_add_vertex(Vector3(-length * 0.52, 0.004, -span * 0.16))
		im.surface_add_vertex(Vector3(-length * 0.3, 0.012, 0))
		im.surface_add_vertex(Vector3(-length * 0.52, 0.004, span * 0.16))
	if id == "canard":
		im.surface_add_vertex(Vector3(length * 0.42, 0.012, -span * 0.18))
		im.surface_add_vertex(Vector3(length * 0.42, 0.012, span * 0.18))
	im.surface_end()
	return im
