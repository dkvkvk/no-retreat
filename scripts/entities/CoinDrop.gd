extends DropActor

## 灵石（P2 局外经济）：怪按概率掉落，磁吸拾取逻辑同经验宝石，
## 外观为代码绘制的金色八边形。拾取后计入本局灵石，死亡时入账存档。


var value := Balance.COIN_VALUE



func _ready():
	var sprite: Sprite2D = AssetRegistry.make_sprite("drop.coin")
	add_child(sprite)
	VFX.drop_halo(sprite)
	VFX.drop_spawn_for(self, VFX.C_GOLD)
	Juice.pop(self, 1.3)


func _physics_process(delta: float) -> void:
	move_toward_player(delta)


func _on_body_entered(body: Node) -> void:
	collect_if_player(body, _collect)


func _collect() -> void:
	VFX.pickup_pop(global_position, VFX.C_GOLD)
	Audio.play("sfx.pickup", false, randf_range(1.5, 1.8), 0.22)
	game.add_run_coins(value)
