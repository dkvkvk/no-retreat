class_name CombatResolver
extends RefCounted


static func enemy_hit(health: int, amount: int, velocity: Vector2, impulse: Vector2,
	boss: bool, source_weapon_id: String) -> Dictionary:
	if health <= 0 or amount <= 0:
		return {}
	var next_health: int = maxi(health - amount, 0)
	var resistance: float = Balance.BOSS_KNOCKBACK_RESIST if boss else 1.0
	return {
		"health": next_health,
		"knockback": (velocity + impulse * resistance).limit_length(Balance.KNOCKBACK_MAX),
		"lethal": next_health == 0,
		"source_weapon_id": source_weapon_id,
	}


static func contact_damage(contact_total: float, delta: float) -> float:
	return maxf(0.0, Balance.PLAYER_DAMAGE_RATE * contact_total * delta)
