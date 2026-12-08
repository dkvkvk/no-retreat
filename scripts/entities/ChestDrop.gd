extends DropActor

## 宝箱（P4）：妖王必掉，走过去开启，随机奖励——
##   材料礼包 / 免材料免斩妖直接给一把已持有法宝 +1 级 / 灵石。
## 外观代码绘制：棕木箱 + 金边 + 锁扣，带轻微浮动。



var _t := 0.0


func _ready():
	add_to_group("chests")  # 掉落指示用
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0
	shape.shape = circle
	add_child(shape)
	var sprite: Sprite2D = AssetRegistry.make_sprite("drop.chest")
	add_child(sprite)
	VFX.drop_halo(sprite)
	# 光柱：妖王必掉的重要奖励，远处也要能看到
	var beam := Sprite2D.new()
	beam.texture = AssetRegistry.get_texture("fx.glow")
	beam.scale = Vector2(1.0, 5.0)
	beam.modulate = Color(1.0, 0.85, 0.4, 0.22)
	beam.z_index = -1
	add_child(beam)
	VFX.drop_spawn_for(self, VFX.C_GOLD)
	Juice.pop(self, 1.4)


func _process(delta):
	_t += delta
	# 轻微上下浮动，提示可拾取
	position.y += sin(_t * 3.0) * 4.0 * delta


func _on_body_entered(body: Node) -> void:
	collect_if_player(body, _collect)


func _collect() -> void:
	Audio.play("sfx.pickup", false, 1.0, 0.35)
	VFX.explosion(global_position, 150.0, VFX.C_GOLD)
	VFX.screen_flash(VFX.C_GOLD, 0.20, 0.3)
	match LootDirector.chest_reward(randf()):
		"materials":
			_give_materials()
		"upgrade":
			if not _give_free_upgrade():
				_give_coins()
		_:
			_give_coins()


func _give_materials() -> void:
	player.add_material("scrap", Balance.CHEST_SCRAP_AMOUNT)
	player.add_material("crystal", Balance.CHEST_CRYSTAL_AMOUNT)
	_float("藏宝匣：%s x%d  %s x%d" % [
		Weapons.material_name("scrap"), Balance.CHEST_SCRAP_AMOUNT,
		Weapons.material_name("crystal"), Balance.CHEST_CRYSTAL_AMOUNT,
	], Color(0.6, 1.0, 0.85))


## 免材料免斩妖直接升级；已全满级时返回 false（上层回退成灵石）
func _give_free_upgrade() -> bool:
	var id: String = player.random_upgradable_weapon()
	if id == "" or not player.force_upgrade_weapon(id):
		return false
	_float("藏宝匣：%s 升阶！" % Weapons.get_def(id).get("name", id), Color(1.0, 0.85, 0.3))
	return true


func _give_coins() -> void:
	var coins := randi_range(Balance.CHEST_COIN_MIN, Balance.CHEST_COIN_MAX)
	game.call_deferred("add_run_coins", coins)
	_float("藏宝匣：灵石 +%d" % coins, Color(1.0, 0.85, 0.3))


func _float(msg: String, color: Color) -> void:
	Juice.damage_number(game, global_position + Vector2(0, -60), msg, {"color": color, "scale": 1.5})
