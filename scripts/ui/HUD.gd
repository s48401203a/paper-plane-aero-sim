class_name HUD
extends CanvasLayer

const _WX := preload("res://scripts/world/WeatherKit.gd")

var thrower: ThrowController
var plane: PaperPlane
var _font: Font
var _list: VBoxContainer
var _filter: LineEdit
var _list_toggle: Button
var _steps_toggle: Button
var _title: Label
var _meta: RichTextLabel
var _telem: Label
var _power: ProgressBar
var _hint: Label
var _result: Label
var _wind: Label
var _buttons: Array[Button] = []
var _list_open := false
var _steps_open := false
var _venue_btn: Button
var _wx_box: HBoxContainer
var _wx_hint: Label
var _wx_btns: Array[Button] = []


func setup(t: ThrowController, p: PaperPlane) -> void:
	thrower = t
	plane = p
	_font = _cjk_font()
	_build()
	_rebuild_list()
	GameState.plane_changed.connect(_on_plane_changed)
	GameState.flight_ended.connect(_on_flight_ended)
	GameState.venue_changed.connect(func(_i: bool) -> void: _refresh_weather_bar())
	GameState.weather_changed.connect(func(_k: int) -> void: _refresh_weather_bar())


func _cjk_font() -> Font:
	return UiFont.get_font()


func _style_label(l: Label, size: int, col: Color) -> void:
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)


func _panel(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 6
	return sb


func _build() -> void:
	var left := PanelContainer.new()
	left.anchor_left = 0
	left.anchor_top = 0
	left.anchor_right = 0
	left.anchor_bottom = 1
	left.offset_left = 16
	left.offset_top = 16
	left.offset_right = 330
	left.offset_bottom = -16
	left.add_theme_stylebox_override("panel", _panel(Color(0.95, 0.91, 0.82, 0.9)))
	add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	var h := Label.new()
	h.text = "折法图鉴"
	_style_label(h, 22, Color(0.22, 0.17, 0.12))
	lv.add_child(h)
	var sub := Label.new()
	sub.text = "输入名称筛选，默认只显示当前折法"
	_style_label(sub, 13, Color(0.38, 0.32, 0.24))
	lv.add_child(sub)
	_filter = LineEdit.new()
	_filter.placeholder_text = "筛选折法…"
	_filter.add_theme_font_override("font", _font)
	_filter.add_theme_font_size_override("font_size", 15)
	_filter.clear_button_enabled = true
	_filter.text_changed.connect(_on_filter_changed)
	lv.add_child(_filter)
	_list_toggle = Button.new()
	_list_toggle.text = "展开全部折法"
	_list_toggle.add_theme_font_override("font", _font)
	_list_toggle.add_theme_font_size_override("font_size", 13)
	_list_toggle.pressed.connect(_toggle_list)
	lv.add_child(_list_toggle)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	var right := PanelContainer.new()
	right.anchor_left = 1
	right.anchor_right = 1
	right.anchor_top = 0
	right.offset_left = -420
	right.offset_right = -16
	right.offset_top = 16
	right.offset_bottom = 0
	right.add_theme_stylebox_override("panel", _panel(Color(0.16, 0.14, 0.11, 0.72)))
	add_child(right)
	var rv := VBoxContainer.new()
	right.add_child(rv)
	_title = Label.new()
	_style_label(_title, 24, Color(0.98, 0.94, 0.86))
	rv.add_child(_title)
	_steps_toggle = Button.new()
	_steps_toggle.text = "展开折法步骤"
	_steps_toggle.add_theme_font_override("font", _font)
	_steps_toggle.add_theme_font_size_override("font_size", 13)
	_steps_toggle.pressed.connect(_toggle_steps)
	rv.add_child(_steps_toggle)
	_meta = RichTextLabel.new()
	_meta.bbcode_enabled = true
	_meta.fit_content = true
	_meta.scroll_active = false
	_meta.add_theme_font_override("normal_font", _font)
	_meta.add_theme_font_size_override("normal_font_size", 14)
	_meta.custom_minimum_size = Vector2(380, 0)
	rv.add_child(_meta)

	var bottom := PanelContainer.new()
	bottom.anchor_left = 0.5
	bottom.anchor_right = 0.5
	bottom.anchor_top = 1
	bottom.anchor_bottom = 1
	bottom.offset_left = -280
	bottom.offset_right = 280
	bottom.offset_top = -118
	bottom.offset_bottom = -16
	bottom.add_theme_stylebox_override("panel", _panel(Color(0.12, 0.11, 0.09, 0.7)))
	add_child(bottom)
	var bv := VBoxContainer.new()
	bottom.add_child(bv)
	_power = ProgressBar.new()
	_power.min_value = 0
	_power.max_value = 1
	_power.show_percentage = false
	_power.custom_minimum_size = Vector2(0, 16)
	bv.add_child(_power)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_hint, 15, Color(0.95, 0.9, 0.8))
	bv.add_child(_hint)
	_wind = Label.new()
	_wind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_wind, 13, Color(0.8, 0.86, 0.92))
	bv.add_child(_wind)

	_telem = Label.new()
	_telem.anchor_left = 1
	_telem.anchor_right = 1
	_telem.anchor_top = 1
	_telem.anchor_bottom = 1
	_telem.offset_left = -430
	_telem.offset_right = -16
	_telem.offset_top = -210
	_telem.offset_bottom = -128
	_telem.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_telem, 16, Color(0.98, 0.97, 0.92))
	add_child(_telem)

	_result = Label.new()
	_result.anchor_left = 0.5
	_result.anchor_right = 0.5
	_result.anchor_top = 0.5
	_result.offset_left = -280
	_result.offset_right = 280
	_result.offset_top = -40
	_result.offset_bottom = 40
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_result, 22, Color(1, 0.96, 0.82))
	_result.visible = false
	add_child(_result)
	_build_weather_bar()
	_refresh_meta()


func _build_weather_bar() -> void:
	var bar := PanelContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.offset_left = -420
	bar.offset_right = 420
	bar.offset_top = 12
	bar.offset_bottom = 96
	bar.add_theme_stylebox_override("panel", _panel(Color(0.14, 0.13, 0.11, 0.78)))
	add_child(bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	bar.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	_venue_btn = Button.new()
	_venue_btn.add_theme_font_override("font", _font)
	_venue_btn.add_theme_font_size_override("font_size", 13)
	_venue_btn.pressed.connect(func() -> void: GameState.set_indoor(not GameState.venue_indoor))
	row.add_child(_venue_btn)
	var reload_btn := Button.new()
	reload_btn.text = "重新载入"
	reload_btn.add_theme_font_override("font", _font)
	reload_btn.add_theme_font_size_override("font_size", 13)
	reload_btn.pressed.connect(_reload_page)
	row.add_child(reload_btn)
	_wx_box = HBoxContainer.new()
	_wx_box.add_theme_constant_override("separation", 4)
	row.add_child(_wx_box)
	for i in _WX.count():
		var b := Button.new()
		b.text = _WX.label(i)
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 12)
		var kind := i
		b.pressed.connect(func() -> void: GameState.set_weather(kind))
		_wx_box.add_child(b)
		_wx_btns.append(b)
	_wx_hint = Label.new()
	_wx_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_wx_hint, 12, Color(0.86, 0.82, 0.72))
	col.add_child(_wx_hint)
	_refresh_weather_bar()


func _refresh_weather_bar() -> void:
	if _venue_btn:
		_venue_btn.text = "室内赛馆" if GameState.venue_indoor else "室外试飞场"
	if _wx_box:
		_wx_box.modulate = Color(0.45, 0.45, 0.45, 1.0) if GameState.venue_indoor else Color.WHITE
	for i in _wx_btns.size():
		var on := (not GameState.venue_indoor) and i == GameState.weather
		_wx_btns[i].modulate = Color(1.15, 1.05, 0.8) if on else Color.WHITE
		_wx_btns[i].disabled = GameState.venue_indoor
	if _wx_hint:
		_wx_hint.text = _WX.hint(GameState.weather, GameState.venue_indoor) + "   V 切场地  ·  F 切天气  ·  右键拖动瞄准"


func _reload_page() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("location.replace(location.pathname + '?t=' + Date.now())")
		return
	# 桌面端没有页面可刷，重载场景，别让按钮点了没反应
	var err := get_tree().reload_current_scene()
	if err != OK:
		push_error("重新载入场景失败 (错误 %d)" % err)


func _on_filter_changed(text: String) -> void:
	if text.strip_edges() != "":
		_list_open = false
	_rebuild_list()


func _toggle_list() -> void:
	_list_open = not _list_open
	if _list_open and _filter:
		_filter.text = ""
	_rebuild_list()


func _plane_matches(p: Dictionary, q: String) -> bool:
	if q == "":
		return true
	var zh := str(p.get("name_zh", "")).to_lower()
	var en := str(p.get("name_en", "")).to_lower()
	var id := str(p.get("id", "")).to_lower()
	return q in zh or q in en or q in id


func _rebuild_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	_buttons.clear()
	var q := ""
	if _filter:
		q = _filter.text.strip_edges().to_lower()
	var filtering := q != ""
	var shown := 0
	for p in PlaneCatalog.planes:
		var id := str(p.get("id", ""))
		if filtering:
			if not _plane_matches(p, q):
				continue
		elif not _list_open and id != GameState.selected_id:
			continue
		var b := Button.new()
		b.text = "%s  ·  %s" % [p.get("name_zh", ""), p.get("name_en", "")]
		b.add_theme_font_override("font", _font)
		b.add_theme_font_size_override("font_size", 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(270, 28)
		b.set_meta("plane_id", id)
		b.pressed.connect(func() -> void: GameState.select_plane(id))
		_list.add_child(b)
		_buttons.append(b)
		shown += 1
	if shown == 0:
		var empty := Label.new()
		empty.text = "没有匹配的折法"
		_style_label(empty, 13, Color(0.45, 0.38, 0.28))
		_list.add_child(empty)
	if _list_toggle:
		if filtering:
			_list_toggle.text = "筛选中 · 点此看当前折法"
		elif _list_open:
			_list_toggle.text = "收起列表"
		else:
			_list_toggle.text = "展开全部折法"
	_highlight()


func _highlight() -> void:
	for b in _buttons:
		var on: bool = str(b.get_meta("plane_id", "")) == GameState.selected_id
		b.modulate = Color(1.1, 1.0, 0.85) if on else Color.WHITE


func _toggle_steps() -> void:
	_steps_open = not _steps_open
	_refresh_meta()


func _on_plane_changed(_id: String) -> void:
	_steps_open = false
	if _filter and _filter.text.strip_edges() == "":
		_list_open = false
	_rebuild_list()
	_refresh_meta()
	_result.visible = false


func _on_flight_ended(stats: Dictionary) -> void:
	_result.visible = true
	_result.text = "落地  水平距离 %.2f m   航迹 %.1f m   空中 %.1f s\nP 回放本趟   ·   R 再投" % [
		float(stats.get("distance_m", 0.0)),
		float(stats.get("path_m", 0.0)),
		float(stats.get("time_s", 0.0)),
	]


func _refresh_meta() -> void:
	var p := GameState.current_plane()
	if p.is_empty():
		return
	_title.text = "%s" % p.get("name_zh", "")
	var steps: Array = p.get("fold_steps", [])
	var step_txt := ""
	for i in steps.size():
		step_txt += "%d. %s\n" % [i + 1, steps[i]]
	var rec: Dictionary = p.get("throw", {})
	var best := GameState.best_for(str(p.get("id", "")))
	_meta.text = "[color=#d9c9a6]%s[/color]\n%s\n%s\n翼展 %.0f cm · 机长 %.0f cm · 翼面积 %.0f cm² · %.2f g\n推荐 %s\n个人最佳 %.2f m" % [
		p.get("name_en", ""),
		p.get("origin", ""),
		p.get("record_note", ""),
		float(p.get("span_m", 0)) * 100.0,
		float(p.get("length_m", 0)) * 100.0,
		float(p.get("area_m2", 0)) * 10000.0,
		float(p.get("mass_g", 0)),
		rec.get("hint", ""),
		best,
	]
	if step_txt != "":
		if _steps_open:
			_meta.text += "\n\n[color=#cbb892]折法[/color]\n" + step_txt
		else:
			_meta.text += "\n\n[color=#cbb892]折法[/color]  %d 步（默认收起）" % steps.size()
	if _steps_toggle:
		_steps_toggle.text = "收起折法步骤" if _steps_open else "展开折法步骤"


func _process(_dt: float) -> void:
	if thrower == null or plane == null:
		return
	_power.value = thrower.power
	var w := GameState.live_wind(Vector3.ZERO)
	if GameState.venue_indoor:
		_wind.text = "室内静风  0.0 m/s    比赛馆 · 无阵风"
	else:
		_wind.text = "风  %.1f m/s  向 %.0f°    [ / ] 风速  - / = 风向  ·  %s" % [
			w.length(),
			rad_to_deg(atan2(w.z, w.x)),
			_WX.label(GameState.weather),
		]
	if thrower.phase == ThrowController.Phase.AIM:
		_hint.text = "右键拖动瞄准 · 空格/左键蓄力 · 轻点轻滑 / 满力冲高"
	elif thrower.phase == ThrowController.Phase.CHARGE:
		_hint.text = "蓄力 %.0f%%  ·  出手 %.1f m/s  ·  仰角 %.0f°  ·  抛出迎角 %.1f°" % [
			thrower.power * 100.0,
			thrower.current_speed_preview(),
			thrower.pitch,
			thrower.launch_alpha_deg(),
		]
	elif thrower.phase == ThrowController.Phase.FLY:
		_hint.text = "看这趟的姿态 · 力度/仰角/风向都会改轨迹"
	elif thrower.phase == ThrowController.Phase.REPLAY:
		if plane.replay_paused:
			_hint.text = "已暂停 · 拖鼠标绕机看俯仰/滚转 · ← → 逐帧 · 空格继续 · R 再投"
		else:
			_hint.text = "回放中 · 空格暂停 · 鼠标绕机观察姿态 · R 再投"
	else:
		_hint.text = "已落地 · P 回放  ·  R 再投  ·  点左侧换折法"
	var st := plane.state
	var dist := st.ground_distance() if st.time > 0.0 or st.flying else 0.0
	_telem.text = "水平距离  %6.2f m\n航迹      %6.2f m\n高度      %6.2f m\n空速      %6.2f m/s\n迎角      %6.1f°\n升阻比    %6.2f\n时间      %6.2f s" % [
		dist,
		st.path_length,
		st.pos.y,
		st.last_airspeed,
		rad_to_deg(st.last_alpha),
		st.last_ld,
		st.time,
	]
