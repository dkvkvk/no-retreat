extends CanvasLayer

## 主菜单（U5）：项目主场景。开始游戏切换到战斗场景，
## 最高纪录从 SaveGame 读取（user://records.json）。
##
## 缓慢移动的水墨背景和山风中的符纸。

const BG_OVERSCAN := 1.08      # 背景放大倍数，给漂移留余量
const DRIFT_X := 26.0          # 水平漂移幅度（像素）
const DRIFT_Y := 12.0          # 垂直漂移幅度
const DRIFT_SPEED_X := 0.11    # 角速度（越小越慢）
const DRIFT_SPEED_Y := 0.07
const PULSE_SPEED := 0.6       # 灵光脉动速度
const PULSE_DEPTH := 0.08      # 脉动幅度

var _bg: TextureRect
var _bg_base := Vector2.ZERO
var _t := 0.0


func _ready():
	Audio.play_music("bgm.menu")
	_setup_background_motion()
	_setup_talismans()
	_setup_character_picker()
	_setup_difficulty_picker()
	_setup_settings_button()
	_setup_achievements_button()

	var records := SaveGame.load_records()
	%RecordsLabel.text = "最高纪录　守夜 %d:%02d　·　斩妖 %d　·　修为 %d　·　灵石 %d（万宝楼可花）" % [
		int(records["best_time"]) / 60,
		int(records["best_time"]) % 60,
		records["best_kills"],
		records["best_level"],
		int(records["coins"]),
	]
	# Web 版跑在浏览器里没有窗口可关，隐藏退出按钮
	if OS.has_feature("web"):
		%QuitButton.hide()
	# 测试钩子（HANDOVER §3）：MS_AUTOSTART=1 直接进战斗，省去手点菜单（探针/压测用）
	if OS.get_environment("MS_AUTOSTART") == "1":
		_on_start_button_pressed()


## 背景：放大一点并以中心为轴，之后做正弦漂移就不会露出边缘
func _setup_background_motion() -> void:
	_bg = $Background
	_bg.texture = AssetRegistry.get_texture("bg.menu")
	_bg.pivot_offset = _bg.size / 2.0
	_bg.scale = Vector2(BG_OVERSCAN, BG_OVERSCAN)
	_bg_base = _bg.position


## 符纸飘落：符纸贴图代码绘制（5x8 的黄纸 + 一点朱砂符印），不需要美术素材。
## 世界观：山风卷着镇魔幡的符纸飘过山门。
func _setup_talismans() -> void:
	var papers := CPUParticles2D.new()
	papers.name = "Talismans"
	papers.texture = AssetRegistry.get_texture("proj.talisman_particle")
	papers.position = Vector2(960, -60)
	papers.amount = 28
	papers.lifetime = 13.0
	papers.preprocess = 13.0
	papers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	papers.emission_rect_extents = Vector2(1120, 40)
	papers.direction = Vector2(0, 1)
	papers.spread = 22.0
	papers.gravity = Vector2(16, 30)
	papers.initial_velocity_min = 20.0
	papers.initial_velocity_max = 44.0
	papers.angular_velocity_min = -70.0
	papers.angular_velocity_max = 70.0
	papers.scale_amount_min = AssetRegistry.compute_world_scale("proj.talisman_particle").x * 0.85
	papers.scale_amount_max = AssetRegistry.compute_world_scale("proj.talisman_particle").x * 1.15
	papers.color = Color(1.0, 0.97, 0.88, 0.92)
	add_child(papers)

func _process(delta: float) -> void:
	_t += delta
	if _bg != null:
		# 极缓慢视差漂移：两个不同周期叠加，看不出循环点
		_bg.position = _bg_base + Vector2(
			sin(_t * DRIFT_SPEED_X) * DRIFT_X,
			cos(_t * DRIFT_SPEED_Y) * DRIFT_Y
		)
		# 灵光呼吸
		var pulse: float = 1.0 - PULSE_DEPTH + PULSE_DEPTH * sin(_t * PULSE_SPEED)
		_bg.modulate = Color(pulse, pulse, pulse, 1.0)


func _on_start_button_pressed():
	Audio.play("sfx.pickup", false, 1.6, 0.25)
	Fader.fade_to_scene("res://survivors_game.tscn")


func _on_shop_button_pressed():
	Audio.play("sfx.pickup", false, 1.6, 0.25)
	Fader.fade_to_scene("res://shop.tscn")


func _on_quit_button_pressed():
	get_tree().quit()


## ---------- 身份选择（P7 多角色）----------
## 主菜单直接选身份（3 张卡），选择写入存档；进战斗后由 player._apply_character() 生效。
## 配色是代码调色；想要各自独立的行走表，见 XIANXIA_ART_PROMPTS.md 第八节 B 组提示词。

const CHAR_CARD_W := 320.0
const CHAR_CARD_H := 140.0
const CHAR_GAP := 24.0
var _char_cards: Array = []
var _char_caption: Label = null


## 视频背景（P7）：桌面版播放 menu_loop.ogv（用户 AI 生成、CI 转码 OGV）；
## Web 版跳过（视频不进 Web 包，保留代码动效，省 1.7MB 首载）。
func _setup_character_picker() -> void:
	var cur: String = Characters.current_id()
	var defs: Array = Characters.LIST
	var total: float = defs.size() * CHAR_CARD_W + (defs.size() - 1) * CHAR_GAP

	var cap := Label.new()
	cap.set_anchors_preset(Control.PRESET_CENTER)
	cap.offset_left = -500
	cap.offset_top = -96
	cap.offset_right = 500
	cap.offset_bottom = -32
	cap.text = "— 选 择 身 份 —"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM   # 文字贴矩形底边，避免最小高度把它顶出去
	cap.add_theme_font_size_override("font_size", 28)
	# 上一行「最高纪录/灵石」是两行文字，会略微溢出它自己的矩形——把字号和矩形收紧，
	# 否则它会压住下面这行「选择身份」（2026-09-24 用户截图反馈的糅杂之一）
	var rec := get_node_or_null("%RecordsLabel")
	if rec != null:
		rec.offset_top = -150
		rec.offset_bottom = -106
		rec.add_theme_font_size_override("font_size", 30)
	cap.add_theme_color_override("font_color", Color(0.75, 0.88, 0.82))
	cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	cap.add_theme_constant_override("outline_size", 8)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 别吞掉旁边难度按钮的点击
	add_child(cap)
	_char_caption = cap

	for i in defs.size():
		var def: Dictionary = defs[i]
		var id: String = str(def["id"])
		var x0: float = -total / 2.0 + float(i) * (CHAR_CARD_W + CHAR_GAP)
		var card := Button.new()
		card.set_anchors_preset(Control.PRESET_CENTER)
		card.offset_left = x0
		card.offset_top = -24
		card.offset_right = x0 + CHAR_CARD_W
		card.offset_bottom = -24 + CHAR_CARD_H
		card.text = ""
		card.pressed.connect(_on_character_clicked.bind(id))
		add_child(card)
		var ppath := "portrait." + id
		if AssetRegistry.has(ppath):
			var pic := TextureRect.new()
			pic.position = Vector2(8, 22)
			pic.size = Vector2(58, 72)
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			# ⚠️ 不设 expand_mode 的话，TextureRect 的最小尺寸 = 贴图尺寸（96x96），
			# 我设的 50x50 会被顶大，头像就压到右边的名字和描述上（2026-09-24 截图发现）
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.texture = AssetRegistry.get_texture(ppath)
			card.add_child(pic)
		var nm := Label.new()
		nm.set_anchors_preset(Control.PRESET_FULL_RECT)
		nm.offset_left = 70
		nm.offset_top = 8
		nm.offset_right = -56  # 让开右上角的签名法宝徽章（它也是 TextureRect，判定会拿它比重叠）
		nm.offset_bottom = -84
		nm.text = str(def["name"])
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.add_theme_font_size_override("font_size", 30)
		nm.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(nm)
		var ds := Label.new()
		ds.set_anchors_preset(Control.PRESET_FULL_RECT)
		# ⚠️ FULL_RECT 锚点下 offset_top 是"从卡片顶边向下"的位移，
		# 写成负值 = 把整块文字推到卡片外面（会压住标题和上一行）——这正是糅杂的根因。
		ds.offset_top = 65
		ds.offset_bottom = -6
		ds.offset_left = 74   # 让开左边的头像栏（头像占 8..66），否则文字会压在人物身上
		ds.offset_right = -10
		ds.text = str(def["desc"])
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ds.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		ds.clip_text = true
		ds.add_theme_font_size_override("font_size", 17)
		ds.add_theme_color_override("font_color", Color(0.86, 0.90, 0.87))
		ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(ds)
		# 签名法宝徽章（右上角）：让「选角色即选武器」一眼可见
		# 守山人没有签名法宝，用本命飞剑当招牌
		var sig: String = str(def.get("signature_weapon", ""))
		if sig == "":
			sig = "shuriken"
		var acc: Color = def.get("accent", Color(0.45, 0.95, 1.0))
		var disk := Panel.new()
		disk.position = Vector2(CHAR_CARD_W - 46.0, 8.0)
		disk.size = Vector2(38.0, 38.0)
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = Color(0.04, 0.06, 0.09, 0.88)
		dsb.border_color = acc
		dsb.set_border_width_all(2)
		dsb.set_corner_radius_all(19)
		disk.add_theme_stylebox_override("panel", dsb)
		disk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(disk)
		var badge := TextureRect.new()
		badge.position = Vector2(CHAR_CARD_W - 42.0, 12.0)
		badge.size = Vector2(30.0, 30.0)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ipath: String = str(Weapons.get_def(sig).get("icon", ""))
		if ipath != "" and AssetRegistry.has(ipath):
			badge.texture = AssetRegistry.get_texture(ipath)
		card.add_child(badge)
		_char_cards.append({"id": id, "card": card, "nm": nm, "ds": ds})
	_refresh_character_picker()


func _on_character_clicked(id: String) -> void:
	SaveGame.set_character(id)
	Audio.play("sfx.pickup", false, 1.4, 0.3)
	_refresh_character_picker()


func _refresh_character_picker() -> void:
	var cur: String = Characters.current_id()
	for c in _char_cards:
		var sel: bool = str(c["id"]) == cur
		var card: Button = c["card"]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.11, 0.15, 0.9) if sel else Color(0.05, 0.07, 0.1, 0.55)
		var acc: Color = Characters.get_def(str(c["id"])).get("accent", Color(0.45, 0.95, 1.0))
		sb.border_color = acc if sel else Color(acc.r * 0.42, acc.g * 0.42, acc.b * 0.42, 0.6)
		sb.set_border_width_all(4 if sel else 2)
		sb.set_corner_radius_all(10)
		card.add_theme_stylebox_override("normal", sb)
		var sbh := StyleBoxFlat.new()
		sbh.bg_color = Color(0.09, 0.14, 0.19, 0.92) if sel else Color(0.07, 0.11, 0.15, 0.7)
		sbh.border_color = acc if sel else Color(acc.r * 0.6, acc.g * 0.6, acc.b * 0.6, 0.75)
		sbh.set_border_width_all(4 if sel else 2)
		sbh.set_corner_radius_all(10)
		card.add_theme_stylebox_override("hover", sbh)
		card.add_theme_stylebox_override("pressed", sbh)
		card.add_theme_stylebox_override("focus", sb)
		var acc2: Color = Characters.get_def(str(c["id"])).get("accent", Color(1, 0.92, 0.6))
		(c["nm"] as Label).add_theme_color_override("font_color",
			acc2.lightened(0.25) if sel else Color(0.75, 0.82, 0.9))
		(c["ds"] as Label).modulate.a = 1.0 if sel else 0.55



## ---------- 难度（P7）：寻常 / 凶险 / 修罗，写入存档的 settings ----------

var _diff_buttons: Array = []


func _setup_difficulty_picker() -> void:
	var cap := Label.new()
	cap.set_anchors_preset(Control.PRESET_CENTER)
	cap.offset_left = -620
	cap.offset_top = -76
	cap.offset_right = -530
	cap.offset_bottom = -36
	cap.text = "难度"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_font_size_override("font_size", 24)
	cap.add_theme_color_override("font_color", Color(0.8, 0.86, 0.92))
	add_child(cap)

	var x := -520.0
	for d in Balance.DIFFICULTIES:
		var b := Button.new()
		b.set_anchors_preset(Control.PRESET_CENTER)
		b.offset_left = x
		b.offset_top = -78
		b.offset_right = x + 100
		b.offset_bottom = -34
		b.text = str(d["name"])
		b.tooltip_text = str(d["desc"])
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_on_difficulty_clicked.bind(str(d["id"])))
		add_child(b)
		_diff_buttons.append({"id": str(d["id"]), "btn": b})
		x += 108.0

	# 说明只走 tooltip（鼠标悬浮）：另起一行会压在身份卡上（试过，截图发现）
	_refresh_difficulty()


func _on_difficulty_clicked(id: String) -> void:
	SaveGame.set_setting("difficulty", id)
	Audio.play("sfx.pickup", false, 1.5, 0.3)
	_refresh_difficulty()


func _refresh_difficulty() -> void:
	var cur: String = Balance.difficulty_id()
	for e in _diff_buttons:
		var sel: bool = str(e["id"]) == cur   # 当前难度：亮色描边高亮
		var b: Button = e["btn"]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.16, 0.2, 0.92) if sel else Color(0.05, 0.07, 0.1, 0.55)
		sb.border_color = Color(1.0, 0.78, 0.42, 0.95) if sel else Color(0.3, 0.45, 0.55, 0.5)
		sb.set_border_width_all(3 if sel else 2)
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", sb)
		var sbh := sb.duplicate()
		sbh.bg_color = Color(0.13, 0.2, 0.25, 0.95)
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("pressed", sbh)
		b.add_theme_color_override("font_color",
			Color(1, 0.9, 0.55) if sel else Color(0.72, 0.8, 0.86))



## ---------- 设置（P7）：抖动强度 / 音乐 / 音效，写入存档 ----------

const SETTINGS_PANEL = preload("res://scripts/ui/SettingsPanel.gd")
const ACHIEVEMENT_PANEL = preload("res://scripts/ui/AchievementPanel.gd")
var _settings_panel: CanvasLayer
var _ach_panel: CanvasLayer


func _setup_settings_button() -> void:
	var b := Button.new()
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.offset_left = -420
	b.offset_top = 360
	b.offset_right = -180
	b.offset_bottom = 440
	b.text = "设 置"
	b.add_theme_font_size_override("font_size", 40)
	b.pressed.connect(_open_settings)
	add_child(b)


func _setup_achievements_button() -> void:
	var b := Button.new()
	b.set_anchors_preset(Control.PRESET_CENTER)
	b.offset_left = 180
	b.offset_top = 360
	b.offset_right = 420
	b.offset_bottom = 440
	b.text = "成 就"
	b.add_theme_font_size_override("font_size", 40)
	b.pressed.connect(_open_achievements)
	add_child(b)


func _open_achievements() -> void:
	if not is_instance_valid(_ach_panel):
		_ach_panel = ACHIEVEMENT_PANEL.new()
		add_child(_ach_panel)


func _open_settings() -> void:
	if not is_instance_valid(_settings_panel):
		_settings_panel = SETTINGS_PANEL.new()
		_settings_panel.name = "SettingsUI"
		add_child(_settings_panel)
		Audio.play("sfx.pickup", false, 1.2, 0.3)
