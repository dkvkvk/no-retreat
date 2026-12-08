extends CanvasLayer

## 升级三选一界面。present() 会暂停游戏并随机展示 3 张强化卡，
## 本节点 process_mode 设为 Always，所以暂停时卡片仍可点击。


var player: CharacterBody2D
var choices: Array = []


func present(p_player: CharacterBody2D) -> void:
	if visible:
		return
	player = p_player
	# 卡池只有属性卡（武器改为掉落物 + 材料升级，见 WEAPON_SYSTEM.md）
	var pool: Array = Upgrades.LIST.duplicate()
	pool.shuffle()
	choices = pool.slice(0, 3)
	%Title.text = "★ 升级！选一张强化 ★"
	for i in 3:
		var card: Button = get_node("Card%d" % i)
		# 文字放在独立 Label 里（图标占卡片顶部居中，Button 自带文字会压在图标上）
		card.text = ""
		var text_label: Label = get_node("Card%d/Card%dText" % [i, i])
		text_label.text = "%s\n%s" % [choices[i]["name"], choices[i]["desc"]]
		# 卡片图标（P5）：无贴图时隐藏图标槽
		var icon_slot: TextureRect = get_node("Card%d/Card%dIcon" % [i, i])
		var icon_path: String = choices[i].get("icon", "")
		if icon_path != "" and AssetRegistry.has(icon_path):
			icon_slot.texture = AssetRegistry.get_texture(icon_path)
			icon_slot.show()
		else:
			icon_slot.hide()
	get_parent().pauses.push(&"level_up")
	show()


func _choose(index: int) -> void:
	player.apply_upgrade(choices[index]["id"])
	Audio.play("sfx.pickup", false, 1.6, 0.25)
	hide()
	get_parent().pauses.pop(&"level_up")


func _on_card_0_pressed():
	_choose(0)


func _on_card_1_pressed():
	_choose(1)


func _on_card_2_pressed():
	_choose(2)
