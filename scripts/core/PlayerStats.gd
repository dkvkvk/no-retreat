class_name PlayerStats
extends RefCounted

var max_health: float = Balance.PLAYER_MAX_HEALTH
var health: float = Balance.PLAYER_MAX_HEALTH
var xp := 0
var level := 1
var xp_to_next: int = Balance.xp_for_level(1)
var speed_mult := 1.0
var fire_rate_mult := 1.0
var bullet_damage := 1
var pickup_radius: float = Balance.PICKUP_RADIUS


func initialize(character: Dictionary, permanent: Dictionary) -> float:
	max_health = roundf((Balance.PLAYER_MAX_HEALTH + Balance.SHOP_HP_PER_LEVEL * int(permanent.get("hp", 0))) * float(character.get("health_mult", 1.0)))
	health = max_health
	bullet_damage = 1 + Balance.SHOP_DMG_PER_LEVEL * int(permanent.get("dmg", 0))
	speed_mult = (1.0 + Balance.SHOP_SPD_PER_LEVEL * int(permanent.get("spd", 0))) * float(character.get("speed_mult", 1.0))
	fire_rate_mult = float(character.get("fire_rate_mult", 1.0))
	pickup_radius = Balance.PICKUP_RADIUS * (1.0 + Balance.SHOP_MAG_PER_LEVEL * int(permanent.get("mag", 0)))
	return roundf(Balance.MANA_MAX * float(character.get("mana_max_mult", 1.0)))


func add_xp(amount: int, reward_multiplier: float) -> bool:
	xp += int(round(amount * reward_multiplier))
	if xp < xp_to_next:
		return false
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = Balance.xp_for_level(level)
	health = minf(health + Balance.LEVEL_UP_HEAL, max_health)
	return true


func apply_upgrade(id: String) -> void:
	for card: Dictionary in Upgrades.LIST:
		if card["id"] != id:
			continue
		var amount: float = float(card["amount"])
		match id:
			"speed":
				speed_mult += amount
			"fire_rate":
				fire_rate_mult += amount
			"damage":
				bullet_damage += int(amount)
			"max_health":
				max_health += amount
				health = minf(health + amount, max_health)
			"magnet":
				pickup_radius *= amount
		return
