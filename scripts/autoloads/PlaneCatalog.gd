extends Node
## 自动导入 data/planes.json 以及 data/folds/*.json 中的折法。

signal catalog_ready

var planes: Array[Dictionary] = []
var by_id: Dictionary = {}
var paper_defaults: Dictionary = {}


func _ready() -> void:
	reload()


func reload() -> void:
	planes.clear()
	by_id.clear()
	var root := JsonFile.read_dict("res://data/planes.json")
	if root.has("paper_defaults"):
		if typeof(root["paper_defaults"]) == TYPE_DICTIONARY:
			paper_defaults = root["paper_defaults"]
		else:
			push_error("planes.json 的 paper_defaults 应为字典")
	elif not root.is_empty():
		push_warning("planes.json 缺少 paper_defaults，纸张参数将回落到脚本默认值")
	planes = FoldLibrary.load_all()
	for p in planes:
		by_id[str(p.get("id", ""))] = p
	catalog_ready.emit()


func count() -> int:
	return planes.size()


func get_plane(id: String) -> Dictionary:
	return by_id.get(id, {})


func get_at(index: int) -> Dictionary:
	if index < 0 or index >= planes.size():
		return {}
	return planes[index]


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for p in planes:
		out.append(str(p.get("id", "")))
	return out
