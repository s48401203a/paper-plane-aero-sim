class_name JsonFile
extends Object
## 带错误上报的 JSON 读写：打开、读取、解析、写入的失败都会报出来，不静默吞掉。


## 读取 JSON 字典。文件缺失时：required=true 报错，false 静默返回空字典。
static func read_dict(path: String, required: bool = true) -> Dictionary:
	if not FileAccess.file_exists(path):
		if required:
			push_error("JSON 文件不存在: %s" % path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("JSON 文件无法打开: %s (错误 %d)" % [path, FileAccess.get_open_error()])
		return {}
	var text := f.get_as_text()
	var read_err := f.get_error()
	f.close()
	if read_err != OK and read_err != ERR_FILE_EOF:
		push_error("JSON 文件读取失败: %s (错误 %d)" % [path, read_err])
		return {}
	var json := JSON.new()
	var parse_err := json.parse(text)
	if parse_err != OK:
		push_error("JSON 解析失败: %s 第 %d 行: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("JSON 根节点应为字典: %s (实际类型 %d)" % [path, typeof(json.data)])
		return {}
	return json.data


## 写出 JSON 字典，返回错误码；失败时同时报错。
static func write_dict(path: String, data: Dictionary) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		var open_err := FileAccess.get_open_error()
		push_error("JSON 文件无法写入: %s (错误 %d)" % [path, open_err])
		return open_err if open_err != OK else FAILED
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	var write_err := f.get_error()
	f.close()
	if write_err != OK:
		push_error("JSON 写入失败: %s (错误 %d)" % [path, write_err])
		return write_err
	return OK
