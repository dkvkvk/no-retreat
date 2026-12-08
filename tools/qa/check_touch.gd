extends SceneTree

## 触屏操作（P2b）的回归测试：本机没有触摸屏，靠 MS_TOUCH=1 强制开启触屏层。
##
## 注意：headless 的 --script 模式下 **合成 InputEvent 投递不可靠**（实测 flush 后仍时有时无），
## 而且 CharacterBody2D 在这里也不会真的位移。所以这里直接驱动触屏层的方法
## （_press / _drag / _release 就是 _input 的分发目标），验证的是"触屏逻辑 + 与玩家的接线"；
## "角色真的被摇杆推着走"由 tools/qa/touch_probe 在真实运行里验证（见 LOOPS.md）。
##
## 用法：MS_TOUCH=1 --headless --script res://tools/qa/check_touch.gd，末行 TOUCH PASS / FAIL

var _f := 0
var _game: Node
var _player: Node
var _touch: Node
var _fails: Array = []
var _mana0 := 0.0
var _stage := 0


func _initialize() -> void:
	change_scene_to_file("res://survivors_game.tscn")


func _fail(msg: String) -> void:
	_fails.append(msg)


func _process(_delta: float) -> bool:
	_f += 1
	if _game == null:
		_game = root.get_node_or_null("Game")
		if _game == null:
			if _f > 120:
				print("TOUCH FAIL: 等不到 /root/Game")
				return true
			return false
		_setup()
		_stage = 1
		return false

	match _stage:
		1:
			if _f >= 4:
				_check_drag()
				_touch._release(0)
				_stage = 2
		2:
			if _f >= 8:
				_check_release()
				_check_button()
				_check_utils()
				_report()
				return true
	return false


func _setup() -> void:
	_player = _game.get_node_or_null("Player")
	if _player == null:
		_fail("找不到 Player")
		return
	_player.max_health = 1000000
	_player.health = 1000000
	_player.mana = _player.mana_max
	_player.skills.tick(1000.0)

	var nodes: Array = get_nodes_in_group("touch_input")
	if nodes.is_empty():
		_fail("MS_TOUCH=1 时触屏层没有创建")
		return
	_touch = nodes[0]
	if _player._touch_dir() != Vector2.ZERO:
		_fail("还没碰摇杆，方向就不是零")
	# 抓摇杆 -> 往右拖到底
	_touch._press(0, _touch._base_pos + Vector2(6, 0))
	_touch._drag(0, _touch._base_pos + Vector2(400, 0))
	_mana0 = _player.mana


func _check_drag() -> void:
	var d: Vector2 = _player._touch_dir()
	if d.x < 0.9 or absf(d.y) > 0.15:
		_fail("摇杆拖到最右后方向不对：%s" % str(d))
	# 半程应该是模拟量（不是只有 0/1）
	_touch._drag(0, _touch._base_pos + Vector2(48, 0))
	var half: Vector2 = _player._touch_dir()
	if half.x < 0.35 or half.x > 0.65:
		_fail("摇杆半程应该是模拟量，实际 %s" % str(half))
	# 死区内应该归零
	_touch._drag(0, _touch._base_pos + Vector2(6, 0))
	if _player._touch_dir() != Vector2.ZERO:
		_fail("死区内没有归零：%s" % str(_player._touch_dir()))
	# 拖回最右，方便下一步验证松手
	_touch._drag(0, _touch._base_pos + Vector2(400, 0))


func _check_release() -> void:
	if _player._touch_dir() != Vector2.ZERO:
		_fail("松手后方向没有归零：%s" % str(_player._touch_dir()))


func _check_button() -> void:
	var id: String = str(_player.skill_slots[0])
	if id == "":
		_fail("技能槽 1 是空的，没法测神通按钮")
		return
	var enabled_buttons := 0
	for button: Dictionary in _touch._buttons:
		if button["base"].visible:
			enabled_buttons += 1
	if enabled_buttons != 1:
		_fail("开局触屏只能看到一个神通按钮")
	_touch._press(1, _touch._buttons[0]["center"])
	if _player.mana >= _mana0:
		_fail("点神通按钮没有消耗灵力（%.1f -> %.1f）" % [_mana0, _player.mana])
	if _player.get_skill_cooldown(id) <= 0.0:
		_fail("点神通按钮没有进入冷却")
	var bar = _game.get_node_or_null("HUD/SkillBar")
	if bar == null:
		_fail("找不到 HUD/SkillBar")
	elif bar._slots[0]["panel"].visible:
		_fail("触屏时只显示可点的神通按钮，隐藏重复的 HUD 图标")


## 触屏三个功能入口：拾取 / 乾坤袋 / 暂停（手机上没有 F / B / Esc，这三个必须可点）
func _check_utils() -> void:
	var ui = _game.get_node_or_null("InventoryUI")
	if ui == null:
		_fail("找不到 InventoryUI")
	else:
		_touch._press(9, _touch._util[1]["center"])
		if not ui.visible:
			_fail("点触屏「乾坤袋」按钮没有打开面板")
		if not _has_close_button(ui):
			_fail("乾坤袋面板没有「关闭」按钮：手机上打开就永远关不掉（没有 Esc）")
		ui.toggle()
		if ui.visible:
			_fail("toggle() 没能收起乾坤袋")

	var pu = _game.get_node_or_null("PauseUI")
	if pu == null:
		_fail("找不到 PauseUI")
	else:
		_touch._press(9, _touch._util[2]["center"])
		if not pu.visible:
			_fail("点触屏「暂停」按钮没有暂停")
		if not _game.get_tree().paused:
			_fail("触屏暂停按钮没有真的暂停游戏树")
		pu.resume()

	# 竖屏提示层必须存在（结构断言；实际翻转窗口宽高比无法在 headless 下模拟）
	if _touch._portrait == null:
		_fail("没有竖屏提示层")

	# 替换面板死锁回归：法宝位满时捡第 5 把会弹面板，收起时必须解除暂停
	# 凑满 4 格（不能用 while：已持有的法宝 add_weapon 会返回 true 但不增格，会死循环）
	_player.add_weapon("chain_lightning")
	_player.add_weapon("boomerang")
	var drop5 = load("res://weapon_drop.tscn").instantiate()
	_game.add_child(drop5)
	drop5.setup("mine")
	drop5.global_position = _player.global_position
	var inv2 = _game.get_node_or_null("InventoryUI")
	inv2.ask_replace("mine", drop5)
	if not _game.get_tree().paused:
		_fail("替换面板没有暂停游戏")
	inv2._close_replace()
	if _game.get_tree().paused:
		_fail("关闭替换面板后游戏仍在暂停（死锁）")
	if inv2.visible:
		_fail("关闭替换面板后面板仍然可见")
	_player.drop_weapon("chain_lightning")

	# 拾取：造一个玩家没持有的法宝，强制进入"提示可见"状态，再点拾取按钮
	if _player.has_weapon("aura"):
		_fail("测试前置不成立：玩家已持有 aura")
	var drop = load("res://weapon_drop.tscn").instantiate()
	_game.add_child(drop)
	drop.setup("aura")
	drop.global_position = _player.global_position
	drop._hint.visible = true
	if not drop.can_touch_pickup():
		_fail("走进提示范围后 can_touch_pickup 仍为 false")
	_touch._press(9, _touch._util[0]["center"])
	if not _player.has_weapon("aura"):
		_fail("点触屏「拾取」按钮没有捡到法宝")


## 在面板里找有没有一个写着「关闭」的按钮（递归子节点）
func _has_close_button(node: Node) -> bool:
	for c in node.get_children():
		if c is Button and String((c as Button).text).find("关闭") >= 0:
			return true
		if _has_close_button(c):
			return true
	return false


func _report() -> void:
	if _fails.is_empty():
		print("TOUCH PASS")
	else:
		for m in _fails:
			print("TOUCH FAIL: ", m)
		print("TOUCH FAIL")
