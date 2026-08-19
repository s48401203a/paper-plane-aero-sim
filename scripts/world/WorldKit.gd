class_name WorldKit
extends Object
## 场景搭建共用工具：网格实例、常用材质、3D 标牌。


static func plain_mat(col: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func unshaded_mat(col: Color, transparent := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func cylinder(top_r: float, bottom_r: float, height: float) -> CylinderMesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bottom_r
	cyl.height = height
	return cyl


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func sphere(radius: float, height: float) -> SphereMesh:
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = height
	return sph


static func add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material = null, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	if mat:
		mi.material_override = mat
	if name != "":
		mi.name = name
	parent.add_child(mi)
	return mi


static func add_label3d(parent: Node3D, text: String, size: int, pos: Vector3, col: Color, billboard := true) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.font = UiFont.get_font()
	lb.font_size = size
	lb.position = pos
	lb.modulate = col
	if billboard:
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(lb)
	return lb
