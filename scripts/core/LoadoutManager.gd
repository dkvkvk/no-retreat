class_name LoadoutManager
extends RefCounted

signal changed
signal passive_changed(id: String, level: int, evolved: bool)

var weapons: Array
var materials: Dictionary
var skill_books := 0
var slots: Array = ["", "", "", ""]


func get_weapon(id: String) -> Dictionary:
	var entry: Dictionary = _find(id)
	return entry.duplicate()


func _find(id: String) -> Dictionary:
	for entry: Dictionary in weapons:
		if entry["id"] == id:
			return entry
	return {}


func has_weapon(id: String) -> bool:
	return not _find(id).is_empty()


func _entry(id: String) -> Dictionary:
	var definition: Dictionary = Weapons.get_def(id)
	if definition.is_empty():
		return {}
	var skills: Array = definition["skills"]
	return {"id": id, "level": 1, "active_skill": skills[0], "kills": 0}


func add_weapon(id: String) -> bool:
	if has_weapon(id):
		return true
	var entry: Dictionary = _entry(id)
	if entry.is_empty() or weapons.size() >= Weapons.MAX_SLOTS:
		return false
	weapons.append(entry)
	_changed(id, 1)
	return true


func replace_weapon_at(index: int, id: String) -> bool:
	if index < 0 or index >= weapons.size() or has_weapon(id):
		return false
	var entry: Dictionary = _entry(id)
	if entry.is_empty():
		return false
	var old_id: String = str(weapons[index]["id"])
	weapons[index] = entry
	passive_changed.emit(old_id, 0, false)
	_changed(id, 1)
	return true


func drop_weapon(id: String) -> void:
	var index: int = slot_for(id)
	if index < 0:
		return
	weapons.remove_at(index)
	passive_changed.emit(id, 0, false)
	_sync_slots()
	changed.emit()


func slot_for(id: String) -> int:
	for i in weapons.size():
		if weapons[i]["id"] == id:
			return i
	return -1


func set_level(id: String, level: int) -> bool:
	var entry: Dictionary = _find(id)
	if entry.is_empty():
		return false
	var definition: Dictionary = Weapons.get_def(id)
	var rank: int = clampi(level, 1, int(definition["max_level"]))
	entry["level"] = rank
	_changed(id, rank)
	return true


func _changed(id: String, level: int) -> void:
	_sync_slots()
	passive_changed.emit(id, level, Weapons.is_maxed(Weapons.get_def(id), level))
	changed.emit()


func _sync_slots() -> void:
	for i in slots.size():
		slots[i] = ""
		if i >= weapons.size():
			continue
		var entry: Dictionary = weapons[i]
		var id: String = str(entry["id"])
		var available: Array = available_skills(id)
		if not entry["active_skill"] in available:
			entry["active_skill"] = available[0]
		slots[i] = entry["active_skill"]


func available_skills(weapon_id: String) -> Array:
	var definition: Dictionary = Weapons.get_def(weapon_id)
	var result: Array = definition.get("skills", []).duplicate()
	if result.is_empty():
		return result
	for fusion: Dictionary in Skills.FUSIONS:
		var unlocked := true
		for required: String in fusion["requires"]:
			if not has_weapon(Skills.weapon_of_skill(required)):
				unlocked = false
				break
		if unlocked:
			result.append(fusion["result"])
	return result


func set_active_skill(weapon_id: String, skill_id: String, use_book := true) -> bool:
	var entry: Dictionary = _find(weapon_id)
	if entry.is_empty() or not skill_id in available_skills(weapon_id):
		return false
	if entry["active_skill"] == skill_id:
		return true
	if use_book and skill_books <= 0:
		return false
	if use_book:
		skill_books -= 1
	entry["active_skill"] = skill_id
	_sync_slots()
	changed.emit()
	return true


func add_kill_credit(source := "") -> void:
	if not source.is_empty():
		var entry: Dictionary = _find(source)
		if not entry.is_empty():
			entry["kills"] = int(entry["kills"]) + 1
	else:
		for entry: Dictionary in weapons:
			entry["kills"] = int(entry["kills"]) + 1
	changed.emit()


func add_material(id: String, amount: int) -> void:
	materials[id] = material_count(id) + amount
	changed.emit()


func material_count(id: String) -> int:
	return int(materials.get(id, 0))


func can_upgrade_weapon(id: String) -> bool:
	var entry: Dictionary = _find(id)
	if entry.is_empty():
		return false
	var definition: Dictionary = Weapons.get_def(id)
	var level: int = int(entry["level"])
	return not Weapons.is_maxed(definition, level) \
		and int(entry["kills"]) >= int(definition["kills_per_level"]) * level \
		and material_count(str(definition["upgrade_material"])) >= Weapons.upgrade_cost(definition, level)


func upgrade_weapon(id: String) -> bool:
	if not can_upgrade_weapon(id):
		return false
	var definition: Dictionary = Weapons.get_def(id)
	var material: String = str(definition["upgrade_material"])
	var level: int = int(_find(id)["level"])
	materials[material] = material_count(material) - Weapons.upgrade_cost(definition, level)
	return set_level(id, level + 1)


func force_upgrade_weapon(id: String) -> bool:
	var entry: Dictionary = _find(id)
	if entry.is_empty() or Weapons.is_maxed(Weapons.get_def(id), int(entry["level"])):
		return false
	return set_level(id, int(entry["level"]) + 1)


func upgradable_weapons() -> Array[String]:
	var result: Array[String] = []
	for entry: Dictionary in weapons:
		var id: String = str(entry["id"])
		if not Weapons.is_maxed(Weapons.get_def(id), int(entry["level"])):
			result.append(id)
	return result
