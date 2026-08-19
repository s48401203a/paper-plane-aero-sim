class_name SceneChecks
extends Object
## 需要场景树/Autoload 的检查：PlaneCatalog、GameState、PaperPlaneMesh、UiFont、场地尺寸。
## 只能在主场景下跑（`--headless -- --self-test`），因为 Autoload 只在 SceneTree 里存在。

const _WX := preload("res://scripts/world/WeatherKit.gd")
const _GameStateScript := preload("res://scripts/autoloads/GameState.gd")
const _CatalogScript := preload("res://scripts/autoloads/PlaneCatalog.gd")
const _Hangar := preload("res://scripts/world/Hangar.gd")
const _Playfield := preload("res://scripts/world/Playfield.gd")

const _RECORDS := "user://records.json"


static func run(host: Node) -> int:
	var failed := 0
	failed += _check("catalog_indexes_all", _catalog_indexes_all(), "图鉴索引与列表不一致")
	failed += _check("catalog_bounds", _catalog_bounds(), "越界取机型未返回空字典")
	failed += _check("catalog_paper_defaults", _catalog_paper_defaults(), "缺少纸张默认参数")
	failed += _check("state_select_plane", _state_select_plane(), "选机型/信号错误")
	failed += _check("state_select_index", _state_select_index(), "按序号选机型错误")
	failed += _check("state_wind_rules", _state_wind_rules(), "风设置规则错误")
	failed += _check("state_venue_switch", _state_venue_switch(), "场地切换未同步风")
	failed += _check("state_weather_cycle", _state_weather_cycle(), "天气循环/夹紧错误")
	failed += _check("state_live_wind", _state_live_wind(), "实时风与天气不一致")
	failed += _check("state_records", _state_records(), "成绩记录错误")
	failed += _check("mesh_builds_every_fold", _mesh_builds_every_fold(host), "有折法建不出网格")
	failed += _check("mesh_rebuild_stable", _mesh_rebuild_stable(host), "重复 rebuild 网格不稳定")
	failed += _check("mesh_tag_hidden", _mesh_tag_hidden(host), "机型标签应始终隐藏")
	failed += _check("ui_font_cached", _ui_font_cached(), "中文字体未缓存")
	failed += _check("venue_bounds_sane", _venue_bounds_sane(), "馆内/室外尺寸不合理")
	print("SceneChecks failed=%d" % failed)
	if failed == 0:
		print("SceneChecks PASS")
	return failed


static func _check(name: String, ok: bool, detail: String) -> int:
	if ok:
		print("  PASS  %s" % name)
		return 0
	print("  FAIL  %s  %s" % [name, detail])
	return 1


static func _near(a: float, b: float, eps := 1e-5) -> bool:
	return absf(a - b) <= eps


# ---------------- PlaneCatalog ----------------

static func _fresh_catalog() -> Node:
	var cat: Node = _CatalogScript.new()
	cat.reload()
	return cat


static func _catalog_indexes_all() -> bool:
	var cat := _fresh_catalog()
	var count: int = cat.count()
	var ok: bool = count == FoldLibrary.load_all().size() and count > 0
	var ids: PackedStringArray = cat.ids()
	ok = ok and ids.size() == count
	for i in count:
		var p: Dictionary = cat.get_at(i)
		var id := str(p.get("id", ""))
		ok = ok and not id.is_empty() and ids[i] == id
		ok = ok and cat.get_plane(id) == p
	# reload 幂等，不该累积
	cat.reload()
	ok = ok and int(cat.count()) == count
	cat.free()
	return ok


static func _catalog_bounds() -> bool:
	var cat := _fresh_catalog()
	var ok: bool = cat.get_at(-1).is_empty() and cat.get_at(int(cat.count())).is_empty()
	ok = ok and cat.get_plane("no_such_fold").is_empty() and cat.get_plane("").is_empty()
	cat.free()
	return ok


static func _catalog_paper_defaults() -> bool:
	var cat := _fresh_catalog()
	var ok: bool = not cat.paper_defaults.is_empty()
	cat.free()
	return ok


# ---------------- GameState ----------------

static func _fresh_state() -> Node:
	# 不进场景树：_ready 里的读档/存档不参与单元检查
	return _GameStateScript.new()


static func _state_select_plane() -> bool:
	var gs := _fresh_state()
	var seen: Array[String] = []
	gs.plane_changed.connect(func(id: String) -> void: seen.append(id))
	gs.select_plane("no_such_fold")
	var ok: bool = gs.selected_id == "suzanne" and seen.is_empty()
	gs.select_plane("classic_dart")
	ok = ok and gs.selected_id == "classic_dart" and seen == ["classic_dart"]
	ok = ok and str(gs.current_plane().get("id", "")) == "classic_dart"
	gs.free()
	return ok


static func _state_select_index() -> bool:
	var gs := _fresh_state()
	var ids: PackedStringArray = PlaneCatalog.ids()
	gs.select_index(2)
	var ok: bool = gs.selected_id == ids[2]
	gs.select_index(-1)
	ok = ok and gs.selected_id == ids[2]
	gs.select_index(ids.size())
	ok = ok and gs.selected_id == ids[2]
	gs.free()
	return ok


static func _state_wind_rules() -> bool:
	var gs := _fresh_state()
	var emits: Array[Vector3] = []
	gs.wind_changed.connect(func(w: Vector3) -> void: emits.append(w))
	gs.set_wind(Vector3(1.5, 9.0, -0.5))
	# 垂直分量始终归零
	var ok: bool = gs.wind.is_equal_approx(Vector3(1.5, 0.0, -0.5)) and emits.size() == 1
	gs.bump_wind(Vector3(0.5, 0.0, 0.25))
	ok = ok and gs.wind.is_equal_approx(Vector3(2.0, 0.0, -0.25)) and emits.size() == 2
	gs.venue_indoor = true
	gs.set_wind(Vector3(3.0, 0.0, 3.0))
	ok = ok and gs.wind == Vector3.ZERO
	gs.free()
	return ok


static func _state_venue_switch() -> bool:
	var gs := _fresh_state()
	var venues: Array[bool] = []
	gs.venue_changed.connect(func(indoor: bool) -> void: venues.append(indoor))
	gs.set_weather(_WX.Kind.BREEZE)
	gs.set_indoor(true)
	var ok: bool = gs.venue_indoor and gs.wind == Vector3.ZERO and venues == [true]
	# 重复设置同一场地不发信号
	gs.set_indoor(true)
	ok = ok and venues.size() == 1
	gs.set_indoor(false)
	ok = ok and gs.wind.is_equal_approx(_WX.mean_wind(_WX.Kind.BREEZE, false)) and venues == [true, false]
	gs.free()
	return ok


static func _state_weather_cycle() -> bool:
	var gs := _fresh_state()
	var kinds: Array[int] = []
	gs.weather_changed.connect(func(k: int) -> void: kinds.append(k))
	gs.set_weather(999)
	var ok: bool = gs.weather == _WX.count() - 1
	gs.set_weather(-4)
	ok = ok and gs.weather == 0
	# 循环一圈回到起点，并且每次都同步平均风
	for i in _WX.count():
		gs.cycle_weather()
		ok = ok and gs.wind.is_equal_approx(_WX.mean_wind(gs.weather, false))
	ok = ok and gs.weather == 0 and kinds.size() == 2 + _WX.count()
	# 室内不换天气
	gs.set_indoor(true)
	gs.cycle_weather()
	ok = ok and gs.weather == 0
	gs.free()
	return ok


static func _state_live_wind() -> bool:
	var gs := _fresh_state()
	gs.set_weather(_WX.Kind.CROSSWIND)
	var live: Vector3 = gs.live_wind(Vector3(10, 2, 0))
	var ok: bool = live.z > 1.0 and gs.aero_mods() == _WX.aero(_WX.Kind.CROSSWIND, false)
	gs.set_indoor(true)
	ok = ok and gs.live_wind(Vector3(10, 2, 0)) == Vector3.ZERO
	ok = ok and gs.aero_mods() == _WX.aero(_WX.Kind.CROSSWIND, true)
	gs.free()
	return ok


static func _state_records() -> bool:
	var backup := ""
	var had := FileAccess.file_exists(_RECORDS)
	if had:
		backup = FileAccess.get_file_as_string(_RECORDS)
	var gs := _fresh_state()
	var ended: Array[Dictionary] = []
	gs.flight_ended.connect(func(s: Dictionary) -> void: ended.append(s))
	gs.record_flight({"id": "suzanne", "distance_m": 32.5})
	var ok: bool = _near(gs.best_for("suzanne"), 32.5) and gs.throws == 1 and ended.size() == 1
	# 更差的一次不覆盖纪录，但仍计次并发信号
	gs.record_flight({"id": "suzanne", "distance_m": 12.0})
	ok = ok and _near(gs.best_for("suzanne"), 32.5) and gs.throws == 2 and ended.size() == 2
	gs.record_flight({"id": "suzanne", "distance_m": 44.0})
	ok = ok and _near(gs.best_for("suzanne"), 44.0)
	# 纪录按机型分开；没投过的返回 0
	gs.record_flight({"id": "classic_dart", "distance_m": 18.0})
	ok = ok and _near(gs.best_for("classic_dart"), 18.0) and _near(gs.best_for("tube"), 0.0)
	# 缺字段时回落到当前机型与 0 米
	gs.selected_id = "tube"
	gs.record_flight({})
	ok = ok and _near(gs.best_for("tube"), 0.0) and gs.throws == 5
	ok = ok and gs.last_stats.is_empty() and ended.size() == 5
	gs.free()
	if had:
		var f := FileAccess.open(_RECORDS, FileAccess.WRITE)
		if f != null:
			f.store_string(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_RECORDS))
	return ok


# ---------------- PaperPlaneMesh ----------------

static func _mesh_of(host: Node) -> PaperPlaneMesh:
	var m := PaperPlaneMesh.new()
	host.add_child(m)
	return m


static func _surface_verts(mesh: Mesh) -> int:
	if mesh == null or mesh.get_surface_count() == 0:
		return 0
	var total := 0
	for i in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		total += verts.size()
	return total


static func _mesh_builds_every_fold(host: Node) -> bool:
	var m := _mesh_of(host)
	var ok := true
	for p in FoldLibrary.load_all():
		m.rebuild(p)
		var id := str(p.get("id", "?"))
		var verts := _surface_verts(m._mesh_inst.mesh)
		if verts < 12:
			print("    %s verts=%d" % [id, verts])
			ok = false
			continue
		var aabb: AABB = m._mesh_inst.mesh.get_aabb()
		# 展示网格约 60 cm，机身不能塌成一片或飞出量级
		if aabb.size.x < 0.05 or aabb.size.x > PaperPlaneMesh.VIEW_LEN * 2.4:
			print("    %s aabb=%s" % [id, str(aabb.size)])
			ok = false
		if aabb.size.z < 0.05 or aabb.size.z > PaperPlaneMesh.VIEW_LEN * 2.4:
			print("    %s aabb=%s" % [id, str(aabb.size)])
			ok = false
		if _surface_verts(m._crease.mesh) < 2:
			print("    %s no creases" % id)
			ok = false
	m.free()
	return ok


static func _mesh_rebuild_stable(host: Node) -> bool:
	var m := _mesh_of(host)
	var suz := FoldLibrary.find_id(FoldLibrary.load_all(), "suzanne")
	m.rebuild(suz)
	var first := _surface_verts(m._mesh_inst.mesh)
	var first_aabb: AABB = m._mesh_inst.mesh.get_aabb()
	m.rebuild(suz)
	var second := _surface_verts(m._mesh_inst.mesh)
	var ok := first == second and first_aabb.size.is_equal_approx(m._mesh_inst.mesh.get_aabb().size)
	ok = ok and m.scale.is_equal_approx(Vector3.ONE)
	# 换折法后网格必须真的换掉
	var dart := FoldLibrary.find_id(FoldLibrary.load_all(), "classic_dart")
	m.rebuild(dart)
	ok = ok and not m._mesh_inst.mesh.get_aabb().size.is_equal_approx(first_aabb.size)
	m.free()
	return ok


static func _mesh_tag_hidden(host: Node) -> bool:
	var m := _mesh_of(host)
	var suz := FoldLibrary.find_id(FoldLibrary.load_all(), "suzanne")
	m.rebuild(suz)
	var ok := m._tag.text == str(suz.get("name_zh", ""))
	m.show_tag(true)
	ok = ok and not m._tag.visible
	m.show_tag(false)
	ok = ok and not m._tag.visible
	m.free()
	return ok


# ---------------- UiFont / 场地 ----------------

static func _ui_font_cached() -> bool:
	var a := UiFont.get_font()
	var b := UiFont.get_font()
	return a != null and a == b


static func _venue_bounds_sane() -> bool:
	# 室内边界由 PaperPlane._live_spec 用 Hangar 常量收进来，必须留出余量且为正
	var ok := _Hangar.HEIGHT - 0.15 > 2.0 and _Hangar.HALF_W - 0.12 > 1.0 and _Hangar.LEN - 0.2 > 2.0
	ok = ok and _Hangar.LEN > _Hangar.HALF_W * 2.0 and _Hangar.HEIGHT < _Hangar.LEN
	# 室外场地必须比 78 m 馆长、比馆宽
	ok = ok and _Playfield.FIELD_LEN > _Hangar.LEN and _Playfield.FIELD_HALF_W > _Hangar.HALF_W
	return ok
