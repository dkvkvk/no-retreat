class_name LootDirector
extends RefCounted


static func weapon_pity_ready(elapsed: float, kills: int, drops: int) -> bool:
	if elapsed > Balance.WEAPON_PITY_TIME or drops >= Balance.WEAPON_PITY_MAX:
		return false
	if drops == 0 and elapsed >= Balance.WEAPON_PITY_FIRST_TIME:
		return true
	return kills >= (drops + 1) * Balance.WEAPON_PITY_KILLS


static func roll_weapon(boss: bool, pity: bool, roll: float) -> bool:
	return boss or pity or roll < Balance.WEAPON_DROP_CHANCE


static func roll_coins(variant: String, roll: float) -> int:
	var rule: Dictionary = Balance.COIN_DROPS.get(variant, {})
	return int(rule.get("amount", 0)) if roll < float(rule.get("chance", 0.0)) else 0


static func experience(value: int, can_drop: bool) -> int:
	return maxi(value, 0) if can_drop else 0


static func roll_materials(boss: bool, scrap_roll: float, crystal_roll: float, book_roll: float) -> Dictionary:
	return {
		"scrap": (4 if boss else 1) if boss or scrap_roll < Balance.MATERIAL_DROP_CHANCE else 0,
		"crystal": 1 if boss or crystal_roll < Balance.CRYSTAL_DROP_CHANCE else 0,
		"book": 1 if book_roll < Balance.SKILL_BOOK_DROP_CHANCE else 0,
	}


static func chest_reward(roll: float) -> String:
	if roll < Balance.CHEST_MATERIAL_CHANCE:
		return "materials"
	if roll < Balance.CHEST_MATERIAL_CHANCE + Balance.CHEST_FREE_UPGRADE_CHANCE:
		return "upgrade"
	return "coins"
