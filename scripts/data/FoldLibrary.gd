class_name FoldLibrary
extends Object
## 纯数据加载，不依赖 Autoload，测试与运行时可共用。


static func load_all() -> Array[Dictionary]:
	var planes: Array[Dictionary] = []
	var by_id := {}
	_load_file("res://data/planes.json", planes, by_id)
	_load_dir("res://data/folds", planes, by_id)
	if planes.is_empty():
		push_error("折法图鉴为空：res://data/planes.json 与 res://data/folds 都没能提供有效折法")
	return planes


static func _load_dir(path: String, planes: Array[Dictionary], by_id: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("折法目录无法打开: %s (错误 %d)" % [path, DirAccess.get_open_error()])
		return
	var err := dir.list_dir_begin()
	if err != OK:
		push_error("折法目录无法遍历: %s (错误 %d)" % [path, err])
		return
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".json"):
			_load_file(path.path_join(name), planes, by_id)
		name = dir.get_next()
	dir.list_dir_end()


static func _load_file(path: String, planes: Array[Dictionary], by_id: Dictionary) -> void:
	var root := JsonFile.read_dict(path)
	if root.is_empty():
		return
	var list: Array = []
	if root.has("planes"):
		if typeof(root["planes"]) != TYPE_ARRAY:
			push_error("折法文件 planes 字段应为数组: %s" % path)
			return
		list = root["planes"]
	elif root.has("id"):
		list = [root]
	else:
		push_error("折法文件缺少 planes 或 id 字段: %s" % path)
		return
	for item in list:
		if typeof(item) != TYPE_DICTIONARY:
			push_error("折法条目应为字典: %s (实际类型 %d)" % [path, typeof(item)])
			continue
		var p: Dictionary = (item as Dictionary).duplicate(true)
		var id := str(p.get("id", ""))
		if id == "":
			push_error("折法条目缺少 id: %s" % path)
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
