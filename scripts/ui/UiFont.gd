class_name UiFont
extends Object
## Web 导出必须内嵌中文字体，SystemFont 在浏览器里没有苹方。

static var _cached: Font


static func get_font() -> Font:
	if _cached != null:
		return _cached
	if ResourceLoader.exists("res://fonts/ui_cjk.otf"):
		var loaded := load("res://fonts/ui_cjk.otf")
		if loaded is Font:
			_cached = loaded
			return _cached
	var ff := FontFile.new()
	var err := ff.load_dynamic_font("res://fonts/ui_cjk.otf")
	if err == OK:
		_cached = ff
		return _cached
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["PingFang SC", "Noto Sans SC", "Noto Sans CJK SC", "Microsoft YaHei", "sans-serif"])
	_cached = sf
	return _cached
