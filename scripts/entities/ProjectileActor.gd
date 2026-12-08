extends Area2D

## 本命飞剑弹体：外观代码绘制的八角星并自旋（无外部素材依赖）。


var travelled_distance = 0
var damage := 1  # 由枪在生成时写入，吃升级加成
var source := "shuriken"  # 斩妖归属（P6 精确归属）：本命飞剑的弹体



func _ready():
	add_child(AssetRegistry.make_sprite("proj.flying_sword"))
	VFX.trail(self, VFX.C_CYAN, 10.0, 10, 0.15)


func _physics_process(delta):
	position += Vector2.RIGHT.rotated(rotation) * Balance.BULLET_SPEED * delta

	travelled_distance += Balance.BULLET_SPEED * delta
	if travelled_distance > Balance.BULLET_RANGE:
		queue_free()
	# 防护：坐标异常立即自毁，防止污染物理空间
	if not is_finite(position.x) or not is_finite(position.y):
		queue_free()


func _on_body_entered(body: Node) -> void:
	if is_queued_for_deletion():
		return
	# body_entered 在物理刷新中触发，节点增删必须延迟执行，
	# 否则会破坏物理空间状态（Godot 会报 flushing queries 错误）
	queue_free()
	if body.has_method("take_damage"):
		# 沿弹道方向击退
		var kb := Vector2.RIGHT.rotated(rotation) * Balance.KNOCKBACK_BULLET
		body.call_deferred("take_damage", damage, kb, source)
