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
	if FileAccess.file_exists("res://data/planes.json"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json"))
		if typeof(data) == TYPE_DICTIONARY and (data as Dictionary).has("paper_defaults"):
			if typeof((data as Dictionary)["paper_defaults"]) == TYPE_DICTIONARY:
				paper_defaults = (data as Dictionary)["paper_defaults"]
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
