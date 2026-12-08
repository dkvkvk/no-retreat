class_name EnemyAbilityController
extends RefCounted

signal windup(tint: Color, duration: float, ring_radius: float)
signal dash_started(direction: Vector2)

enum Phase { CHASE, WINDUP, DASH }

var phase: Phase = Phase.CHASE
var _ability := ""
var _definition: Dictionary
var _remaining := 0.0
var _cooldown := 0.0
var _direction := Vector2.ZERO


func configure(ability: String, initial_cooldown: float) -> void:
	_ability = ability
	_definition = Balance.ABILITIES.get(ability, {})
	_phase_reset(initial_cooldown)


func _phase_reset(cooldown: float) -> void:
	phase = Phase.CHASE
	_remaining = 0.0
	_cooldown = cooldown
	_direction = Vector2.ZERO


func update(delta: float, to_player: Vector2, speed: float, chase_velocity: Vector2) -> Vector2:
	if _ability != "dive" and _ability != "pounce":
		return chase_velocity
	var result := Vector2.ZERO
	match phase:
		Phase.CHASE:
			_cooldown -= delta
			var reach: float = float(_definition["range"])
			if _cooldown > 0.0 or to_player.length() > reach:
				return chase_velocity
			phase = Phase.WINDUP
			_remaining = float(_definition["windup"])
			windup.emit(_definition["flash"], _remaining, reach * 0.22 if _ability == "pounce" else 0.0)
		Phase.WINDUP:
			_remaining -= delta
			if _remaining <= 0.0:
				phase = Phase.DASH
				_remaining = float(_definition["time"])
				_direction = to_player.normalized()
				dash_started.emit(_direction)
		Phase.DASH:
			result = _direction * speed * float(_definition["speed_mult"])
			_remaining -= delta
			if _remaining <= 0.0:
				_phase_reset(float(_definition["cd"]))
	return result
