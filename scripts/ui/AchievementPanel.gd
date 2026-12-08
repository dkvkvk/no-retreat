extends CanvasLayer


func _ready() -> void:
	layer = 44
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)

	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -520
	panel.offset_top = -430
	panel.offset_right = 520
	panel.offset_bottom = 430
	root.add_child(panel)

	var records := SaveGame.load_records()
	var stats: Dictionary = SaveGame.get_stats()
	# 回填：老存档里"早就达标但当时还没这个功能"的成就（例如守夜早就超过 10 分钟）
	var unlocked: Array = SaveGame.sync_achievements()

	var title := Label.new()
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.offset_left = -480
	title.offset_top = -408
	title.offset_right = 480
	title.offset_bottom = -352
	title.text = "成 就    %d / %d" % [unlocked.size(), Achievements.LIST.size()]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
	panel.add_child(title)

	var y := -360.0
	for a in Achievements.LIST:
		var done: bool = unlocked.has(str(a["id"]))
		var cur := Achievements.progress(stats, records, a)
		var row := Label.new()
		row.set_anchors_preset(Control.PRESET_CENTER)
		row.offset_left = -468
		row.offset_top = y
		row.offset_right = 468
		row.offset_bottom = y + 32
		row.text = "%s  %s          %d / %d" % ["★" if done else "·", str(a["name"]), mini(cur, int(a["target"])), int(a["target"])]
		row.add_theme_font_size_override("font_size", 22)
		row.add_theme_color_override("font_color", Color(1, 0.9, 0.5) if done else Color(0.62, 0.7, 0.78))
		panel.add_child(row)
		var sub := Label.new()
		sub.set_anchors_preset(Control.PRESET_CENTER)
		sub.offset_left = -448
		sub.offset_top = y + 31
		sub.offset_right = 468
		sub.offset_bottom = y + 52
		sub.text = str(a["desc"])
		sub.add_theme_font_size_override("font_size", 15)
		sub.add_theme_color_override("font_color", Color(0.5, 0.6, 0.68))
		panel.add_child(sub)
		y += 54.0

	var close := Button.new()
	close.set_anchors_preset(Control.PRESET_CENTER)
	close.offset_left = -120
	close.offset_top = 352
	close.offset_right = 120
	close.offset_bottom = 392
	close.text = "关 闭"
	close.add_theme_font_size_override("font_size", 34)
	close.pressed.connect(queue_free)
	panel.add_child(close)
