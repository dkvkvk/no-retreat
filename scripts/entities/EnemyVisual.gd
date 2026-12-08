extends AnimatedSprite2D

const DIRECTION_DEAD_ZONE := 12.0
const TURN_RESPONSE := 14.0

var _horizontal := 0.0
var _base_scale := Vector2.ONE
var _hurt: Tween
var _flash: Tween


func set_variant(asset_id: String) -> void:
	sprite_frames = AssetRegistry.build_mob_frames(asset_id)
	_base_scale = AssetRegistry.compute_world_scale(asset_id)
	scale = _base_scale
	position.y = AssetRegistry.get_foot_offset_y(asset_id)
	var hit := ShaderMaterial.new()
	hit.shader = preload("res://shaders/hit_flash.gdshader")
	material = hit
	play_walk()


func apply_size_multiplier(multiplier: float) -> void:
	_base_scale *= multiplier
	scale = _base_scale
	position.y *= multiplier


func follow_velocity(horizontal: float, delta: float) -> void:
	_horizontal = lerpf(_horizontal, horizontal, 1.0 - exp(-TURN_RESPONSE * delta))
	if absf(_horizontal) > DIRECTION_DEAD_ZONE:
		flip_h = _horizontal > 0.0


func play_walk() -> void:
	if sprite_frames != null and sprite_frames.has_animation("walk") and not is_playing():
		play("walk")


func play_hurt() -> void:
	if _hurt != null and _hurt.is_valid():
		_hurt.kill()
	_hurt = create_tween()
	_hurt.tween_property(self, "scale", _base_scale * Vector2(1.16, 0.84), 0.05)
	_hurt.tween_property(self, "scale", _base_scale, 0.12)


func flash(tint := Color.WHITE, duration := 0.18) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	if _flash != null and _flash.is_valid():
		_flash.kill()
	shader_material.set_shader_parameter("flash_color", tint)
	shader_material.set_shader_parameter("strength", 0.88)
	_flash = create_tween()
	_flash.tween_property(shader_material, "shader_parameter/strength", 0.0, duration)
