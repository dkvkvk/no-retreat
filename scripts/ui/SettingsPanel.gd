extends CanvasLayer


func _ready() -> void:
	layer = 45
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420
	panel.offset_top = -260
	panel.offset_right = 420
	panel.offset_bottom = 260
	root.add_child(panel)

	var title := Label.new()
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.offset_left = -380
	title.offset_top = -230
	title.offset_right = 380
	title.offset_bottom = -180
	title.text = "设  置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	panel.add_child(title)

	# ⚠️ _slider 的 y 是**相对面板中心**的位移，面板只有 520 高（±260）——
	# 之前传 460/560/660 直接把三个滑杆甩到面板下方 400px 处（截图发现）
	_slider(panel, "抖动强度", -70, float(SaveGame.get_setting("shake", 1.0)),
		func(v: float):
			SaveGame.set_setting("shake", v))
	_slider(panel, "音乐音量", 30, float(SaveGame.get_setting("music", 1.0)),
		func(v: float):
			SaveGame.set_setting("music", v))
	_slider(panel, "音效音量", 130, float(SaveGame.get_setting("sfx", 1.0)),
		func(v: float):
			SaveGame.set_setting("sfx", v))

	var close := Button.new()
	close.set_anchors_preset(Control.PRESET_CENTER)
	close.offset_left = -120
	close.offset_top = 170
	close.offset_right = 120
	close.offset_bottom = 236
	close.text = "关 闭"
	close.add_theme_font_size_override("font_size", 34)
	close.pressed.connect(queue_free)
	panel.add_child(close)


func _slider(panel: Control, label: String, y: float, value: float, on_change: Callable) -> void:
	var cap := Label.new()
	cap.set_anchors_preset(Control.PRESET_CENTER)
	cap.offset_left = -360
	cap.offset_top = y - 46
	cap.offset_right = 360
	cap.offset_bottom = y - 10
	cap.text = label
	cap.add_theme_font_size_override("font_size", 30)
	panel.add_child(cap)

	var row := HSlider.new()
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.offset_left = -360
	row.offset_top = y
	row.offset_right = 240
	row.offset_bottom = y + 34
	row.min_value = 0.0
	row.max_value = 1.5
	row.step = 0.05
	row.value = value
	panel.add_child(row)

	var val := Label.new()
	val.set_anchors_preset(Control.PRESET_CENTER)
	val.offset_left = 260
	val.offset_top = y
	val.offset_right = 360
	val.offset_bottom = y + 34
	val.add_theme_font_size_override("font_size", 26)
	panel.add_child(val)

	var refresh := func(v: float) -> void:
		val.text = "%d%%" % int(round(v * 100.0))
	refresh.call(value)
	row.value_changed.connect(func(v: float):
		refresh.call(v)
		on_change.call(v))
