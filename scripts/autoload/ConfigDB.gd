extends Node

const TABLES := ["balance", "characters", "weapons", "skills", "upgrades", "enemies", "achievements", "map_templates"]
static var _tables: Dictionary


func _ready() -> void:
	for name: String in TABLES:
		_table(name)
	_validate()


static func _table(name: String) -> Dictionary:
	if not _tables.has(name):
		var path: String = "res://data/%s.json" % name
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
			_tables[name] = json.data
		else:
			push_error("ConfigDB: invalid or missing %s (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
			_tables[name] = {}
	return _tables[name]


static func value(table: String, key: String) -> Variant:
	var data: Dictionary = _table(table)
	if not data.has(key):
		push_error("ConfigDB: missing %s.%s" % [table, key])
	var result: Variant = data.get(key)
	_read_only(result)
	return result


static func _read_only(value_to_freeze: Variant) -> void:
	if value_to_freeze is Dictionary:
		for item: Variant in value_to_freeze.values():
			_read_only(item)
		value_to_freeze.make_read_only()
	elif value_to_freeze is Array:
		for item: Variant in value_to_freeze:
			_read_only(item)
		value_to_freeze.make_read_only()


static func vector2() -> Vector2:
	var pair: Array = value("balance", "CAMERA_SHAKE_OFFSET")
	return Vector2(float(pair[0]), float(pair[1]))


static func abilities() -> Dictionary:
	var definitions: Dictionary = value("enemies", "ABILITIES").duplicate(true)
	for id: String in ["dive", "pounce"]:
		var flash: Array = definitions[id]["flash"]
		definitions[id]["flash"] = Color(float(flash[0]), float(flash[1]), float(flash[2]))
	_read_only(definitions)
	return definitions


static func characters() -> Array:
	var definitions: Array = value("characters", "LIST").duplicate(true)
	for entry: Dictionary in definitions:
		var accent: Array = entry["accent"]
		entry["accent"] = Color(float(accent[0]), float(accent[1]), float(accent[2]))
	_read_only(definitions)
	return definitions


func _validate() -> void:
	var character_ids: Dictionary = _ids("characters", "LIST", 4)
	var weapon_ids: Dictionary = _ids("weapons", "LIST", 6)
	var skill_ids: Dictionary = _ids("skills", "LIST", 14)
	_ids("upgrades", "LIST", 5)
	_ids("upgrades", "SHOP", 4)
	_ids("achievements", "LIST", 13)
	_ids("balance", "DIFFICULTIES", 3)

	for character: Dictionary in character_ids.values():
		var signature: String = str(character.get("signature_weapon", ""))
		if signature != "" and not weapon_ids.has(signature):
			push_error("ConfigDB: unknown signature weapon %s" % signature)
		var starter: String = str(character.get("starting_skill", ""))
		var starter_allowed := false
		for weapon_id: String in ["shuriken", signature]:
			var starter_weapon: Dictionary = weapon_ids.get(weapon_id, {})
			var owner: String = str(starter_weapon.get("active_skill_character", ""))
			if (owner.is_empty() or owner == character["id"]) and starter in starter_weapon.get("skills", []):
				starter_allowed = true
				break
		if not starter_allowed:
			push_error("ConfigDB: starting skill %s is unavailable to %s" % [starter, character["id"]])
		_validate_asset(character, "visual")
	for weapon: Dictionary in weapon_ids.values():
		_validate_asset(weapon, "icon")
		var owner: String = str(weapon.get("active_skill_character", ""))
		if not owner.is_empty() and not character_ids.has(owner):
			push_error("ConfigDB: unknown active skill character %s for %s" % [owner, weapon["id"]])
		var skills: Array = weapon.get("skills", [])
		if skills.size() != 2:
			push_error("ConfigDB: weapon %s needs two skills" % weapon["id"])
		for skill: String in skills:
			if not skill_ids.has(skill):
				push_error("ConfigDB: unknown weapon skill %s" % skill)
	for skill: Dictionary in skill_ids.values():
		_validate_asset(skill, "icon")
		if float(skill.get("cd", 0.0)) <= 0 or float(skill.get("mana", -1.0)) < 0:
			push_error("ConfigDB: invalid cooldown/mana for %s" % skill["id"])

	var fusions: Array = value("skills", "FUSIONS")
	if fusions.size() != 2:
		push_error("ConfigDB: expected two fusion definitions")
	for fusion: Dictionary in fusions:
		var ids: Array = fusion.get("requires", []).duplicate()
		ids.append(fusion.get("result", ""))
		for id: String in ids:
			if not skill_ids.has(id):
				push_error("ConfigDB: unknown fusion skill %s" % id)
	var waves: Array = value("balance", "WAVES")
	if waves.size() != 5:
		push_error("ConfigDB: expected five waves")
	var prior := -1.0
	var variants: Dictionary = value("enemies", "MOB_VARIANTS")
	if variants.size() != 4:
		push_error("ConfigDB: expected four enemy variants")
	for enemy: Dictionary in variants.values():
		_validate_asset(enemy, "visual")
	for wave: Dictionary in waves:
		var start: float = float(wave.get("t", -1.0))
		if start <= prior or float(wave.get("spawn", 0.0)) <= 0.0:
			push_error("ConfigDB: waves must have ordered start times and positive spawn intervals")
		prior = start
		var weights: Dictionary = wave.get("weights", {})
		for id: String in weights:
			if not variants.has(id) or float(weights[id]) <= 0.0:
				push_error("ConfigDB: invalid enemy weight for %s" % id)
	var templates: Array = value("map_templates", "TEMPLATES")
	if templates.size() != 9:
		push_error("ConfigDB: expected nine map templates")
	for template: Array in templates:
		if template.size() != 16:
			push_error("ConfigDB: map template must be 16×16")
		for row: String in template:
			if row.length() != 16 or not row.is_valid_filename():
				push_error("ConfigDB: invalid map template row %s" % row)
			for cell: String in row:
				if not cell in ".#CSAcb":
					push_error("ConfigDB: unknown map tile %s" % cell)


func _validate_asset(entry: Dictionary, key: String) -> void:
	var registry: Node = get_tree().root.get_node("AssetRegistry")
	if registry.metadata(str(entry.get(key, ""))).is_empty():
		push_error("ConfigDB: invalid asset %s (%s)" % [entry.get(key, ""), key])


static func _ids(table: String, key: String, expected: int) -> Dictionary:
	var result: Dictionary
	var entries: Variant = value(table, key)
	if not entries is Array:
		push_error("ConfigDB: expected array at %s.%s" % [table, key])
		return result
	for entry: Variant in entries:
		if not entry is Dictionary:
			push_error("ConfigDB: invalid row in %s.%s" % [table, key])
			continue
		var id: String = str(entry.get("id", ""))
		if id.is_empty() or result.has(id):
			push_error("ConfigDB: empty or duplicate id '%s' in %s.%s" % [id, table, key])
		result[id] = entry
	if result.size() != expected:
		push_error("ConfigDB: expected %s entries in %s.%s" % [expected, table, key])
	return result
