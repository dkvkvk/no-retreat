extends Node2D

var _sprite: AnimatedSprite2D
var _actor: CharacterBody2D
var _direction := "down"
var _mirror_right := false


func _ready() -> void:
	_actor = get_parent() as CharacterBody2D
	var asset_id: String = str(Characters.current_def()["visual"])
	var grid: Dictionary = AssetRegistry.metadata(asset_id).get("grid", {})
	var directions: Dictionary = grid.get("dir_cols", {})
	_mirror_right = not directions.has("right")

	var shadow: Sprite2D = AssetRegistry.make_sprite("hero.shadow")
	shadow.modulate.a = 0.64
	add_child(shadow)

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = AssetRegistry.build_hero_frames(asset_id)
	_sprite.scale = AssetRegistry.compute_world_scale(asset_id)
	_sprite.position.y = AssetRegistry.get_foot_offset_y(asset_id)
	add_child(_sprite)
	_sprite.play("idle_down")


func _process(_delta: float) -> void:
	var motion: Vector2 = _actor.velocity
	var moving: bool = motion.length() > 10.0
	if moving:
		if absf(motion.x) > absf(motion.y):
			_direction = "right" if motion.x > 0.0 else "left"
		else:
			_direction = "down" if motion.y > 0.0 else "up"
	var wanted: String = ("walk_" if moving else "idle_") + _direction
	_sprite.flip_h = _mirror_right and _direction == "right"
	if _sprite.animation != wanted:
		_sprite.play(wanted)
