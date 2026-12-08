extends SceneTree

const CASES := [
	{"id": "shou_shan", "signature": "", "skill": "shuriken_burst", "rank": 4, "hp": 1.0, "rate": 1.0, "mana": 1.0},
	{"id": "fu_xiu", "signature": "mine", "skill": "thunder_net", "rank": 3, "hp": 0.75, "rate": 1.0, "mana": 1.4},
	{"id": "jian_xiu", "signature": "orbit_blade", "skill": "blade_storm", "rank": 3, "hp": 1.0, "rate": 1.25, "mana": 1.0},
	{"id": "dan_xiu", "signature": "aura", "skill": "sunburst", "rank": 3, "hp": 1.3, "rate": 0.9, "mana": 1.0},
]
var _failures: Array[String]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var previous: String = SaveGame.get_character()
	var base_hp: float = Balance.PLAYER_MAX_HEALTH + Balance.SHOP_HP_PER_LEVEL * SaveGame.get_upgrade_level("hp")
	var registry: Node = root.get_node("AssetRegistry")
	for case: Dictionary in CASES:
		var id: String = str(case["id"])
		SaveGame.set_character(id)
		if change_scene_to_file("res://survivors_game.tscn") != OK:
			_failures.append("battle scene failed for " + id)
			break
		await scene_changed
		var player: CharacterBody2D = current_scene.player
		_expect(SaveGame.get_character() == id and Characters.current_id() == id, id, "save round trip")
		_expect(not paused and current_scene.get_node_or_null("StartSelectUI") == null, id, "no starting weapon popup")
		var sword: Dictionary = player.get_weapon("shuriken")
		_expect(sword.get("level") == case["rank"], id, "starting flying sword rank")
		var signature: String = str(case["signature"])
		if signature.is_empty():
			_expect(player.weapon_count() == 1, id, "one starting weapon")
		else:
			_expect(player.get_weapon(signature).get("level") == Balance.SIGNATURE_LEVEL, id, "signature weapon rank")
			_expect(str(sword.get("active_skill", "")) == "", id, "flying sword stays passive when the signature skill is equipped")
		var slots: Array = player.skill_slots
		_expect(slots[0] == case["skill"] and slots.count("") == 3, id, "only key 1 has a starting skill")
		for frame in 10:
			await physics_frame
		_expect(player.skill_slots == slots, id, "entering and running the battle does not activate a second skill")
		var bar: Control = current_scene.get_node("HUD/SkillBar")
		bar._process(0.0)
		var visible_slots := 0
		for view: Dictionary in bar._slots:
			if view["panel"].visible:
				visible_slots += 1
		_expect(visible_slots == 1 and bar._slots[0]["panel"].visible, id, "HUD shows exactly one starting skill")
		var mana: float = player.mana
		player.cast_skill(1)
		_expect(is_equal_approx(player.mana, mana), id, "empty key 2 cannot cast")
		player.cast_skill(0)
		_expect(player.mana < mana, id, "starting skill can be used from key 1")
		_expect(absf(player.max_health - base_hp * float(case["hp"])) < 1.0, id, "health multiplier")
		_expect(is_equal_approx(player.fire_rate_mult, float(case["rate"])), id, "attack speed multiplier")
		_expect(is_equal_approx(player.mana_max, float(case["mana"]) * Balance.MANA_MAX), id, "mana multiplier")
		var hero_frames: SpriteFrames = player.get_node("Hero")._sprite.sprite_frames
		_expect(hero_frames == registry.build_hero_frames("hero." + id), id, "unique visual sheet")
		if not signature.is_empty():
			_expect(player.available_skills("shuriken").has("dash_blade"), id, "the opening rule does not restrict later skill choices")
		_pickup_check(current_scene, player, id, case["skill"])
	SaveGame.set_character("__bogus__")
	_expect(Characters.current_id() == Characters.DEFAULT_ID, "__bogus__", "fallback identity")
	SaveGame.set_character(previous)
	for failure: String in _failures:
		printerr("CHARS FAIL: ", failure)
	if _failures.is_empty():
		print("CHARS PASS")
	quit(0 if _failures.is_empty() else 1)


func _pickup_check(session: Node, player: CharacterBody2D, id: String, opening_skill: String) -> void:
	var drop: Area2D = load("res://weapon_drop.tscn").instantiate()
	session.add_child(drop)
	drop.global_position = player.global_position
	drop.setup("boomerang")
	_expect(player.skill_slots[1] == "", id, "a nearby drop does not activate a second skill")
	drop._try_pickup()
	var slots: Array = player.skill_slots
	_expect(slots[0] == opening_skill and slots[1] == "whirlwind_volley" and slots.count("") == 2,
		id, "picking up the weapon equips its active skill in key 2")


func _expect(condition: bool, id: String, expectation: String) -> void:
	if not condition:
		_failures.append("%s: %s" % [id, expectation])
