class_name FoldLibrary
extends Object
## 纯数据加载，不依赖 Autoload，测试与运行时可共用。


static func load_all() -> Array[Dictionary]:
	var planes: Array[Dictionary] = []
	var by_id := {}
	_load_file("res://data/planes.json", planes, by_id)
	_load_dir("res://data/folds", planes, by_id)
	return planes


static func _load_dir(path: String, planes: Array[Dictionary], by_id: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".json"):
			_load_file(path.path_join(name), planes, by_id)
		name = dir.get_next()
	dir.list_dir_end()


static func _load_file(path: String, planes: Array[Dictionary], by_id: Dictionary) -> void:
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var root: Dictionary = data
	var list: Array = []
	if root.has("planes") and typeof(root["planes"]) == TYPE_ARRAY:
		list = root["planes"]
	elif root.has("id"):
		list = [root]
	for item in list:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = (item as Dictionary).duplicate(true)
		var id := str(p.get("id", ""))
		if id == "":
			continue
		if by_id.has(id):
			by_id[id] = p
			for i in planes.size():
				if str(planes[i].get("id", "")) == id:
					planes[i] = p
					break
		else:
			planes.append(p)
			by_id[id] = p


static func find_id(planes: Array[Dictionary], id: String) -> Dictionary:
	for p in planes:
		if str(p.get("id", "")) == id:
			return p
	return {}
