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
			_expect(player.available_skills("shuriken") == ["shuriken_burst", "dash_blade"], id, "watchman can equip both of his own skills")
		else:
			_expect(player.get_weapon(signature).get("level") == Balance.SIGNATURE_LEVEL, id, "signature weapon rank")
			_expect(str(sword.get("active_skill", "")) == "", id, "flying sword stays passive when the signature skill is equipped")
			_expect(player.available_skills("shuriken").is_empty(), id, "no watchman skills are offered")
			player.skill_books = 1
			_expect(not player.set_active_skill("shuriken", "shuriken_burst"), id, "a skill book cannot equip Sword Burst")
			_expect(not player.set_active_skill("shuriken", "dash_blade", false), id, "direct equip cannot grant Blade Dash")
			_expect(player.skill_books == 1, id, "the book is kept after rejection")
			var bag: CanvasLayer = current_scene.get_node("InventoryUI")
			bag.toggle()
			bag._on_weapon_clicked(0)
			for row: Button in bag._skill_rows:
				_expect(row.disabled, id, "the bag offers no active skills for the flying sword")
			bag.toggle()
		var slots: Array = player.skill_slots
		_expect(slots[0] == case["skill"] and slots.count("") == 3, id, "only key 1 has a starting skill")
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
	SaveGame.set_character("__bogus__")
	_expect(Characters.current_id() == Characters.DEFAULT_ID, "__bogus__", "fallback identity")
	SaveGame.set_character(previous)
	for failure: String in _failures:
		printerr("CHARS FAIL: ", failure)
	if _failures.is_empty():
		print("CHARS PASS")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, id: String, expectation: String) -> void:
	if not condition:
		_failures.append("%s: %s" % [id, expectation])
