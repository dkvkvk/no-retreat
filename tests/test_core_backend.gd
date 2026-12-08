extends SceneTree

var _checks := 0
var _errors: Array[String]


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(description)


func _run() -> void:
	_loadout()
	_starting_loadout()
	_skills()
	_run_and_combat()
	_enemy_ai()
	_pause()
	_save()
	for failure: String in _errors:
		printerr("CORE FAIL: ", failure)
	if _errors.is_empty():
		print("CORE PASS: %d assertions" % _checks)
	quit(0 if _errors.is_empty() else 1)


func _loadout() -> void:
	var loadout := LoadoutManager.new()
	for id: String in ["shuriken", "orbit_blade", "aura", "mine"]:
		_expect(loadout.add_weapon(id), "can equip " + id)
	_expect(not loadout.add_weapon("boomerang"), "cannot add a fifth weapon")
	_expect("inferno_ring" in loadout.available_skills("aura"), "fusion unlocks with both owning weapons")
	loadout.skill_books = 2
	_expect(loadout.set_active_skill("aura", "inferno_ring"), "equip unlocked fusion")
	_expect(loadout.skill_books == 1, "skill swap spends one book")
	_expect(not loadout.set_active_skill("aura", "storm_volley"), "locked fusion cannot be equipped")
	_expect(loadout.skill_books == 1, "failed swap spends no books")
	var last: String = loadout.slots[3]
	_expect(loadout.replace_weapon_at(1, "boomerang"), "slot 2 can be replaced")
	_expect(loadout.slots[1] == "whirlwind_volley" and loadout.slots[3] == last, "replacement preserves other key slots")
	_expect(loadout.slots[2] == "sunburst", "losing a dependency resets the invalid fusion")
	_expect(not loadout.replace_weapon_at(9, "chain_lightning"), "invalid slot replacement fails")
	loadout.add_kill_credit("aura")
	_expect(loadout.get_weapon("aura")["kills"] == 1 and loadout.get_weapon("shuriken")["kills"] == 0, "only the winning weapon gets credit")
	loadout.add_kill_credit("orbit_blade")
	_expect(loadout.get_weapon("aura")["kills"] == 1, "a removed source does not credit a different weapon")
	loadout.add_kill_credit()
	_expect(loadout.get_weapon("aura")["kills"] == 2 and loadout.get_weapon("shuriken")["kills"] == 1, "unknown source credits current loadout")
	var definition: Dictionary = Weapons.get_def("shuriken")
	var material: String = str(definition["upgrade_material"])
	_expect(not loadout.can_upgrade_weapon("shuriken"), "rank up needs kills and material")
	for i in int(definition["kills_per_level"]):
		loadout.add_kill_credit("shuriken")
	loadout.add_material(material, Weapons.upgrade_cost(definition, 1))
	_expect(loadout.upgrade_weapon("shuriken") and loadout.material_count(material) == 0, "rank up spends the required material")
	var changes: Array[bool] = []
	loadout.passive_changed.connect(func(_id: String, _rank: int, evolved: bool) -> void: changes.append(evolved))
	_expect(loadout.set_level("shuriken", 4) and loadout.force_upgrade_weapon("shuriken"), "chest can reach rank 5")
	_expect(changes == [false, true], "rank 5 emits one evolution")
	_expect(not loadout.force_upgrade_weapon("shuriken"), "rank cap is enforced")


func _starting_loadout() -> void:
	var loadout := LoadoutManager.new()
	loadout.equip_starting_loadout(Characters.get_def("dan_xiu"))
	_expect(loadout.weapons.size() == 2, "both starting passives are equipped")
	_expect(loadout.slots.count("") == 3 and loadout.slots[0] == "sunburst", "only the signature skill starts active")
	_expect(loadout.slot_for("aura") == 1 and loadout.weapon_for_skill_slot(0) == "aura", "bag index and skill key are independent")
	_expect(loadout.available_skills("shuriken").is_empty(), "starting flying sword offers no active skills to the alchemist")
	_expect(loadout.add_weapon("mine") and loadout.slots[1] == "thunder_net", "picked-up weapon uses the next free skill key")
	_expect(loadout.replace_weapon_at(1, "orbit_blade") and loadout.slots[0] == "blade_storm", "weapon replacement keeps its assigned skill key")
	_expect(loadout.slots[1] == "thunder_net", "replacing another weapon preserves the mine key")
	loadout.skill_books = 1
	_expect(not loadout.set_active_skill("shuriken", "shuriken_burst") and not loadout.set_active_skill("shuriken", "dash_blade", false), "watchman skills remain exclusive after granting a book")
	_expect(loadout.skill_books == 1, "a rejected exclusive skill never spends a book")
	_expect(loadout.add_weapon("chain_lightning") and not "storm_volley" in loadout.available_skills("chain_lightning"), "fusion cannot borrow a locked flying sword skill")
	loadout.drop_weapon("orbit_blade")
	_expect(loadout.slots[0].is_empty() and loadout.slots[2] == "thunder", "dropping a weapon never shifts another active key")
	loadout.drop_weapon("shuriken")
	_expect(loadout.add_weapon("shuriken") and loadout.skill_slot_for_weapon("shuriken") == -1, "collecting a flying sword again preserves its passive-only status")
	loadout.drop_weapon("shuriken")
	_expect(loadout.replace_weapon_at(0, "shuriken") and loadout.slots[1].is_empty(), "a passive-only replacement releases the old active key")
	_expect(loadout.slots[2] == "thunder", "a passive replacement preserves other skills")
	var watchman := LoadoutManager.new()
	watchman.equip_starting_loadout(Characters.get_def("shou_shan"))
	_expect(watchman.add_weapon("chain_lightning") and "storm_volley" in watchman.available_skills("shuriken"), "the watchman retains the flying sword fusion")


func _skills() -> void:
	var skills := SkillSystem.new()
	var slots := ["dash_blade", "dash_blade", "", ""]
	_expect(skills.try_cast(-1, slots).is_empty(), "invalid hotkey is ignored")
	_expect(skills.try_cast(0, slots) == "dash_blade", "cast spends mana and starts cooldown")
	_expect(skills.cooldown(0, "dash_blade") > 0.0 and skills.cooldown(1, "dash_blade") == 0.0, "cooldown is slot-local")
	_expect(skills.try_cast(0, slots).is_empty(), "cooldown blocks repeat casts")
	_expect(skills.try_cast(1, slots) == "dash_blade", "another slot still casts")
	skills.tick(30.0)
	_expect(is_equal_approx(skills.mana, skills.mana_max), "regen clamps to mana cap")
	var stats := PlayerStats.new()
	var mana: float = stats.initialize(Characters.get_def("fu_xiu"), {"hp": 1, "dmg": 2})
	_expect(mana == 140.0 and stats.health == 90.0 and stats.bullet_damage == 3, "identity and permanent shop upgrades combine")
	stats.apply_upgrade("max_health")
	_expect(stats.health == 115.0 and stats.max_health == 115.0, "health card grants capacity and heal")


func _run_and_combat() -> void:
	var state := RunState.new()
	var waves := WaveDirector.new(Balance.difficulty_def("nightmare"))
	_expect(waves.update_wave(170.0) and str(waves.wave["name"]) == "五更", "five wave thresholds")
	_expect(is_equal_approx(waves.spawn_interval(), 0.26 * 0.76), "difficulty applies to spawn clock")
	_expect(waves.advance_boss(Balance.BOSS_FIRST_DELAY), "initial boss spawns on schedule")
	waves.defeated_boss()
	_expect(is_equal_approx(waves.boss_remaining, Balance.BOSS_INTERVAL) and waves.boss_bonus(2) == 240, "next boss timer and health")
	for i in 5:
		state.record_kill(true)
	_expect(state.victory_reason() == "boss", "five bosses win")
	state.advance(900.0)
	_expect(state.victory_reason() == "time", "900 seconds wins")
	_expect(state.finish() and not state.finish(), "settlement cannot repeat")
	_expect(LootDirector.weapon_pity_ready(1.0, 6, 0), "kill-count pity")
	_expect(LootDirector.weapon_pity_ready(20.0, 0, 0), "time-based first pity")
	_expect(not LootDirector.weapon_pity_ready(151.0, 99, 0), "pity expires")
	_expect(not LootDirector.weapon_pity_ready(30.0, 99, 3), "pity has a cap")
	_expect(LootDirector.roll_weapon(true, false, 1.0), "boss always drops a weapon")
	_expect(LootDirector.experience(10, false) == 0, "split child yields no experience")
	_expect(LootDirector.chest_reward(0.1) == "materials" and LootDirector.chest_reward(0.6) == "upgrade" and LootDirector.chest_reward(0.9) == "coins", "chest selects each reward")
	var hit: Dictionary = CombatResolver.enemy_hit(4, 12, Vector2.ZERO, Vector2(100, 0), true, "")
	_expect(bool(hit["lethal"]) and hit["health"] == 0 and str(hit["source_weapon_id"]).is_empty(), "lethal hit retains its own source")
	_expect(hit["knockback"] == Vector2(20, 0), "boss knockback resistance")
	_expect(CombatResolver.enemy_hit(0, 12, Vector2.ZERO, Vector2.ZERO, false, "mine").is_empty(), "dead enemies are settled once")


func _enemy_ai() -> void:
	var boss := BossAiController.new()
	var target := Vector2(160, 0)
	_expect(boss.update(0.1, target, 170.0) == Vector2(170, 0), "boss chases before telegraphing")
	boss.update(3.0, target, 170.0)
	_expect(boss.phase == BossAiController.Phase.WINDUP, "boss telegraphs the charge")
	boss.update(1.0, target, 170.0)
	var movement: Vector2 = boss.update(0.1, Vector2.UP, 170.0)
	_expect(movement.x > 170.0 and is_zero_approx(movement.y), "boss dash locks its direction")
	boss.update(1.0, Vector2.UP, 170.0)
	_expect(boss.phase == BossAiController.Phase.CHASE, "boss returns to chase")
	var ability := EnemyAbilityController.new()
	ability.configure("dive", 0.0)
	ability.update(0.01, Vector2(5, 0), 400.0, Vector2.ZERO)
	_expect(ability.phase == EnemyAbilityController.Phase.WINDUP, "owl still dives from point-blank range")
	ability.update(0.3, target, 400.0, Vector2.ZERO)
	_expect(ability.update(0.01, Vector2.DOWN, 400.0, Vector2.ZERO).x > 400.0, "owl dash follows the telegraphed direction")


func _pause() -> void:
	var stack := PauseStack.new()
	var transitions: Array[bool] = []
	stack.changed.connect(func(paused: bool) -> void: transitions.append(paused))
	stack.push(&"inventory")
	stack.push(&"replacement")
	stack.push(&"replacement")
	stack.pop(&"replacement")
	_expect(stack.is_paused(), "nested pause keeps other locks")
	stack.pop(&"inventory")
	_expect(stack.is_paused(), "same-reason locks are counted")
	stack.pop(&"replacement")
	_expect(not stack.is_paused() and transitions == [true, false], "only the last release resumes")


func _save() -> void:
	var path: String = "user://test-records-%d.json" % Time.get_ticks_usec()
	var legacy := {
		"coins": 81, "best_kills": 112, "upgrades": {"hp": 2}, "character": "dan_xiu",
		"stats": {"total_kills": 112}, "plugin_data": {"unknown": 7},
		"settings": {"shake": 125, "music": 30, "sfx": 0.45, "difficulty": "hard"},
	}
	_expect(SaveGame._write(legacy, path), "legacy fixture written")
	var migrated: Dictionary = SaveGame.load_path(path)
	_expect(migrated["schema_version"] == 2 and migrated["coins"] == 81 and migrated["upgrades"]["hp"] == 2, "v2 preserves progress")
	_expect(int(migrated["plugin_data"]["unknown"]) == 7 and migrated["character"] == "dan_xiu", "unknown fields and identity survive migration")
	_expect(is_equal_approx(float(migrated["settings"]["shake"]), 1.25) and is_equal_approx(float(migrated["settings"]["music"]), 0.30) and is_equal_approx(float(migrated["settings"]["sfx"]), 0.45), "mixed legacy volume values migrate")
	var on_disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_expect(on_disk is Dictionary and on_disk.get("schema_version") == 2, "migration is saved to disk")
	var stats: Dictionary = Achievements.accumulate({"total_kills": 100}, 12, 300.0, 50, {"win": true, "boss": 1, "character": "dan_xiu"})
	_expect(stats["total_kills"] == 112 and stats["wins"] == 1, "achievement stats accumulate")
	var unlocks: Array = Achievements.new_unlocks(stats, migrated, [])
	_expect(Achievements.LIST.size() == 13 and not unlocks.is_empty(), "achievement definitions and thresholds")
	_expect(Achievements.new_unlocks(stats, migrated, unlocks).is_empty(), "achievement unlocks are idempotent")
	DirAccess.remove_absolute(path)
