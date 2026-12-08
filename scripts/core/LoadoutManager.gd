class_name LoadoutManager
extends RefCounted

signal changed
signal passive_changed(id: String, level: int, evolved: bool)

var weapons: Array
var materials: Dictionary
var skill_books := 0
var _character_id := Characters.DEFAULT_ID

# Active hotkeys are independent of the order of weapons in the bag.
var _skill_weapons: Array[String] = ["", "", "", ""]

var slots: Array[String]:
	get:
		var result: Array[String] = []
		for weapon_id: String in _skill_weapons:
			result.append(str(_find(weapon_id).get("active_skill", "")))
		return result


func equip_starting_loadout(character: Dictionary) -> void:
	_character_id = str(character.get("id", Characters.DEFAULT_ID))
	add_weapon("shuriken", false, int(character.get("base_weapon_level", Balance.BASE_WEAPON_LEVEL)))
	var signature: String = str(character.get("signature_weapon", ""))
	if not signature.is_empty():
		add_weapon(signature, false, int(character.get("signature_level", Balance.SIGNATURE_LEVEL)))
	var skill: String = str(character.get("starting_skill", "shuriken_burst"))
	if not set_active_skill(Skills.weapon_of_skill(skill), skill, false):
		set_active_skill("shuriken", "shuriken_burst", false)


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


func _entry(id: String, activate: bool, rank: int) -> Dictionary:
	var definition: Dictionary = Weapons.get_def(id)
	if definition.is_empty():
		return {}
	var skills: Array = definition["skills"]
	return {
		"id": id, "level": clampi(rank, 1, int(definition["max_level"])),
		"active_skill": skills[0] if activate and _can_use_weapon_skills(definition) else "", "kills": 0,
	}


func add_weapon(id: String, activate := true, rank := 1) -> bool:
	if has_weapon(id):
		return true
	var entry: Dictionary = _entry(id, activate, rank)
	if entry.is_empty() or weapons.size() >= Weapons.MAX_SLOTS:
		return false
	weapons.append(entry)
	if entry["active_skill"] != "":
		_skill_weapons[_skill_weapons.find("")] = id
	_changed(id, int(entry["level"]))
	return true


func replace_weapon_at(index: int, id: String) -> bool:
	if index < 0 or index >= weapons.size() or has_weapon(id):
		return false
	var entry: Dictionary = _entry(id, true, 1)
	if entry.is_empty():
		return false
	var old_id: String = str(weapons[index]["id"])
	var key: int = skill_slot_for_weapon(old_id)
	weapons[index] = entry
	if entry["active_skill"] != "":
		if key == -1:
			key = _skill_weapons.find("")
		_skill_weapons[key] = id
	elif key >= 0:
		_skill_weapons[key] = ""
	_revalidate_active_skills()
	passive_changed.emit(old_id, 0, false)
	_changed(id, 1)
	return true


func drop_weapon(id: String) -> void:
	var index: int = slot_for(id)
	if index < 0:
		return
	weapons.remove_at(index)
	var key: int = skill_slot_for_weapon(id)
	if key >= 0:
		_skill_weapons[key] = ""
	_revalidate_active_skills()
	passive_changed.emit(id, 0, false)
	changed.emit()


func slot_for(id: String) -> int:
	for i in weapons.size():
		if weapons[i]["id"] == id:
			return i
	return -1


func skill_slot_for_weapon(id: String) -> int:
	return -1 if id.is_empty() else _skill_weapons.find(id)


func weapon_for_skill_slot(index: int) -> String:
	return _skill_weapons[index] if index >= 0 and index < _skill_weapons.size() else ""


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
	passive_changed.emit(id, level, Weapons.is_maxed(Weapons.get_def(id), level))
	changed.emit()


func _revalidate_active_skills() -> void:
	for entry: Dictionary in weapons:
		var skill: String = str(entry["active_skill"])
		if skill.is_empty():
			continue
		var id: String = str(entry["id"])
		var allowed: Array = available_skills(id)
		if skill in allowed:
			continue
		entry["active_skill"] = "" if allowed.is_empty() else allowed[0]
		if allowed.is_empty():
			var key: int = skill_slot_for_weapon(id)
			if key >= 0:
				_skill_weapons[key] = ""


func _can_use_weapon_skills(definition: Dictionary) -> bool:
	var owner: String = str(definition.get("active_skill_character", ""))
	return owner.is_empty() or owner == _character_id


func available_skills(weapon_id: String) -> Array:
	var definition: Dictionary = Weapons.get_def(weapon_id)
	if not _can_use_weapon_skills(definition):
		return []
	var result: Array = definition.get("skills", []).duplicate()
	if result.is_empty():
		return result
	for fusion: Dictionary in Skills.FUSIONS:
		var unlocked := true
		for required: String in fusion["requires"]:
			var owner_weapon: String = Skills.weapon_of_skill(required)
			if not has_weapon(owner_weapon) or not _can_use_weapon_skills(Weapons.get_def(owner_weapon)):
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
	var key: int = skill_slot_for_weapon(weapon_id)
	if key == -1:
		key = _skill_weapons.find("")
		if key == -1:
			return false
	if use_book:
		skill_books -= 1
	entry["active_skill"] = skill_id
	_skill_weapons[key] = weapon_id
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
