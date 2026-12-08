class_name BossAiController
extends RefCounted

signal windup(duration: float)
signal dash_started

enum Phase { CHASE, WINDUP, DASH }

var phase: Phase = Phase.CHASE
var _remaining: float = float(Balance.BOSS_CHARGE_PHASE["chase"])
var _direction := Vector2.ZERO


func update(delta: float, to_player: Vector2, speed: float) -> Vector2:
	_remaining -= delta
	match phase:
		Phase.CHASE:
			if _remaining > 0.0:
				return to_player.limit_length(1.0) * speed
			phase = Phase.WINDUP
			_remaining = float(Balance.BOSS_CHARGE_PHASE["windup"])
			windup.emit(_remaining)
		Phase.WINDUP:
			if _remaining <= 0.0:
				phase = Phase.DASH
				_remaining = float(Balance.BOSS_CHARGE_PHASE["dash"])
				_direction = to_player.normalized()
				dash_started.emit()
		Phase.DASH:
			if _remaining > 0.0:
				return _direction * speed * Balance.BOSS_CHARGE_SPEED_MULT
			phase = Phase.CHASE
			_remaining = float(Balance.BOSS_CHARGE_PHASE["chase"])
	return Vector2.ZERO
