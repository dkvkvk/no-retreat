class_name DropActor
extends Area2D

var magnet_speed := 0.0
var _collecting := false

@onready var player: CharacterBody2D = get_tree().get_first_node_in_group("run_player") as CharacterBody2D
@onready var game: Node = get_tree().get_first_node_in_group("run_session")


func move_toward_player(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var direction: Vector2 = player.global_position - global_position
	if direction.length() < player.pickup_radius:
		magnet_speed = maxf(magnet_speed + 1400.0 * delta, 400.0)
		position += direction.normalized() * magnet_speed * delta
	else:
		position += direction.limit_length(1.0) * Balance.GEM_DRIFT_SPEED * delta


func collect_if_player(body: Node, reward: Callable) -> void:
	if body != player or _collecting:
		return
	_collecting = true
	reward.call_deferred()
	queue_free()
