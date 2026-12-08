class_name SkillSystem
extends RefCounted

var mana: float = Balance.MANA_START
var mana_max: float = Balance.MANA_MAX
# Cooldowns follow the skill within its slot, so changing a skill never resets it.
var _cooldowns: Array[Dictionary] = [{}, {}, {}, {}]


func tick(delta: float) -> void:
	mana = minf(mana + Balance.MANA_REGEN * delta, mana_max)
	for slot: Dictionary in _cooldowns:
		for id: String in slot.keys():
			var remaining: float = float(slot[id]) - delta
			if remaining <= 0.0:
				slot.erase(id)
			else:
				slot[id] = remaining


func cooldown(slot: int, id: String) -> float:
	if slot < 0 or slot >= _cooldowns.size():
		return 0.0
	return float(_cooldowns[slot].get(id, 0.0))


func try_cast(slot: int, slots: Array) -> String:
	if slot < 0 or slot >= slots.size() or slot >= _cooldowns.size():
		return ""
	var id: String = str(slots[slot])
	var definition: Dictionary = Skills.get_def(id)
	if definition.is_empty() or cooldown(slot, id) > 0.0:
		return ""
	var cost: float = float(definition["mana"])
	if mana < cost:
		return ""
	mana -= cost
	_cooldowns[slot][id] = float(definition["cd"])
	return id
