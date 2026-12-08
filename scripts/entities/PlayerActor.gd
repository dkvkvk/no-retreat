extends CharacterBody2D

signal health_depleted
signal leveled_up

const SKILL_EXECUTOR = preload("res://scripts/systems/SkillExecutor.gd")

var stats := PlayerStats.new()
var loadout := LoadoutManager.new()
var skills := SkillSystem.new()
var _executor: Node
var _passives: Dictionary
var _char: Dictionary
var hurt_sound_cooldown := 0.0
var _dash_timer := 0.0
var _dash_hits: Dictionary
var _dash_source := "shuriken"

var max_health: float:
	get:
		return stats.max_health
	set(value):
		stats.max_health = value
var health: float:
	get:
		return stats.health
	set(value):
		stats.health = value
var xp: int:
	get:
		return stats.xp
var level: int:
	get:
		return stats.level
var xp_to_next: int:
	get:
		return stats.xp_to_next
var speed_mult: float:
	get:
		return stats.speed_mult
var fire_rate_mult: float:
	get:
		return stats.fire_rate_mult
var bullet_damage: int:
	get:
		return stats.bullet_damage
var pickup_radius: float:
	get:
		return stats.pickup_radius
var mana: float:
	get:
		return skills.mana
	set(value):
		skills.mana = value
var mana_max: float:
	get:
		return skills.mana_max
var skill_slots: Array:
	get:
		return loadout.slots.duplicate()
var weapons: Array:
	get:
		return loadout.weapons.duplicate(true)
var skill_books: int:
	get:
		return loadout.skill_books
	set(value):
		loadout.skill_books = value

func _ready() -> void:
	_char = Characters.current_def()
	var permanent: Dictionary = SaveGame.load_records()["upgrades"]
	skills.mana_max = stats.initialize(_char, permanent)
	skills.mana = skills.mana_max
	_passives = {
		"shuriken": $Gun, "orbit_blade": %OrbitBlades, "aura": %Aura,
		"chain_lightning": %ChainLightning, "boomerang": %Boomerang, "mine": %Mine,
	}
	loadout.passive_changed.connect(_configure_passive)
	loadout.changed.connect(func() -> void: EventBus.loadout_changed.emit(self))
	EventBus.weapon_hit.connect(on_weapon_hit)
	_executor = SKILL_EXECUTOR.new()
	add_child(_executor)
	_executor.initialize(self, _passives)
	add_weapon("shuriken")
	var signature: String = str(_char.get("signature_weapon", ""))
	if not signature.is_empty():
		add_weapon(signature)
		loadout.set_level(signature, int(_char.get("signature_level", Balance.SIGNATURE_LEVEL)))
	%HealthBar.max_value = max_health
	%HealthBar.value = health
	%ManaBar.max_value = mana_max
	%ManaBar.value = mana


func _process(delta: float) -> void:
	skills.tick(delta)
	%ManaBar.value = mana
	for slot in Weapons.MAX_SLOTS:
		if Input.is_action_just_pressed("skill_%d" % (slot + 1)):
			cast_skill(slot)


func apply_character_signature() -> void:
	apply_start_weapon("shuriken")
	var signature: String = str(_char.get("signature_weapon", ""))
	if not signature.is_empty():
		Juice.damage_number(get_parent(), global_position + Vector2(0, -156),
			"签名法宝：%s" % Weapons.get_def(signature).get("name", signature),
			{"color": Color(1.0, 0.85, 0.4), "scale": 1.4})


func apply_start_weapon(id: String) -> void:
	if not has_weapon(id) and not add_weapon(id):
		return
	loadout.set_level(id, int(_char.get("base_weapon_level", Balance.BASE_WEAPON_LEVEL)))
	Juice.damage_number(get_parent(), global_position + Vector2(0, -120),
		"起手：%s" % Weapons.get_def(id).get("name", id), {"color": Color(0.6, 1.0, 1.0), "scale": 1.6})
	VFX.levelup_burst(global_position, VFX.C_CYAN)


func _configure_passive(id: String, rank: int, evolved: bool) -> void:
	var passive: Node = _passives[id]
	if rank == 0:
		passive.deactivate()
	else:
		passive.configure(rank)
		if evolved:
			passive.evolve()


func weapon_count() -> int:
	return loadout.weapons.size()


func has_weapon(id: String) -> bool:
	return loadout.has_weapon(id)


func get_weapon(id: String) -> Dictionary:
	return loadout.get_weapon(id)


func add_weapon(id: String) -> bool:
	return loadout.add_weapon(id)


func replace_weapon_at(slot: int, id: String) -> bool:
	return loadout.replace_weapon_at(slot, id)


func drop_weapon(id: String) -> void:
	loadout.drop_weapon(id)


func set_active_skill(weapon_id: String, skill_id: String, use_book := true) -> bool:
	return loadout.set_active_skill(weapon_id, skill_id, use_book)


func available_skills(id: String) -> Array:
	return loadout.available_skills(id)


func add_kill_credit(source := "") -> void:
	loadout.add_kill_credit(source)


func add_material(id: String, amount := 1) -> void:
	loadout.add_material(id, amount)


func add_skill_book() -> void:
	loadout.skill_books += 1
	loadout.changed.emit()


func material_count(id: String) -> int:
	return loadout.material_count(id)


func can_upgrade_weapon(id: String) -> bool:
	return loadout.can_upgrade_weapon(id)


func upgrade_weapon(id: String) -> bool:
	if not loadout.upgrade_weapon(id):
		return false
	Audio.play("sfx.pickup", false, 1.5, 0.4)
	Juice.pop(self, 1.4, 0.3)
	if Weapons.is_maxed(Weapons.get_def(id), int(get_weapon(id)["level"])):
		Juice.damage_number(get_parent(), global_position + Vector2(0, -120), "★ 满级进化 ★",
			{"color": Color(1.0, 0.85, 0.3), "scale": 2.0})
	return true


func force_upgrade_weapon(id: String) -> bool:
	if not loadout.force_upgrade_weapon(id):
		return false
	Juice.pop(self, 1.4, 0.3)
	return true


func random_upgradable_weapon() -> String:
	var pool: Array[String] = loadout.upgradable_weapons()
	return "" if pool.is_empty() else String(pool.pick_random())


func skill_slot_of(id: String) -> int:
	return loadout.slots.find(id)


func get_skill_cooldown(id: String, slot := -1) -> float:
	return skills.cooldown(skill_slot_of(id) if slot == -1 else slot, id)


func cast_skill(slot: int) -> void:
	var id: String = skills.try_cast(slot, loadout.slots)
	if id.is_empty():
		return
	Audio.play("sfx.skill_cast", false, 1.0, 0.50)
	Juice.pop(self, 1.25, 0.3)
	var source: String = str(loadout.weapons[slot]["id"]) if Skills.is_fusion(id) else Skills.weapon_of_skill(id)
	_executor.execute(id, source)
	EventBus.skill_cast.emit(self, slot, id)


func begin_dash(source: String) -> void:
	_dash_timer = Balance.SKILL_DASH_TIME
	_dash_hits.clear()
	_dash_source = source


## 疾奔途中撞伤贴身的妖（一只怪本次只撞一次）
func _dash_damage() -> void:
	for mob in get_tree().get_nodes_in_group("mobs"):
		if not is_instance_valid(mob) or not (mob is Node2D):
			continue
		if not mob.has_method("take_damage"):
			continue
		var id: int = mob.get_instance_id()
		if _dash_hits.has(id):
			continue
		if global_position.distance_to(mob.global_position) > Balance.SKILL_DASH_HIT_RADIUS:
			continue
		_dash_hits[id] = true
		var kb: Vector2 = (mob.global_position - global_position).normalized() * Balance.KNOCKBACK_BLADE * 1.6
		mob.call_deferred("take_damage", Balance.SKILL_DASH_DAMAGE + bullet_damage - 1, kb, _dash_source)
		VFX.impact(mob.global_position, kb, VFX.C_CYAN)


func character_name() -> String:
	return str(_char.get("name", ""))


## 触屏虚拟摇杆方向（touch_controls.gd 挂在 "touch_input" 组；没有触屏时返回零向量）
func _touch_dir() -> Vector2:
	var nodes: Array = get_tree().get_nodes_in_group("touch_input")
	if nodes.is_empty():
		return Vector2.ZERO
	var d: Vector2 = nodes[0].direction
	return d


func _physics_process(delta):
	hurt_sound_cooldown = maxf(0.0, hurt_sound_cooldown - delta)

	var direction: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# 触屏：叠加虚拟摇杆（没有触屏时是零向量，见 touch_controls.gd）
	direction = (direction + _touch_dir()).limit_length(1.0)
	# 御剑疾影：疾奔期间提速，并撞伤贴上去的妖
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		_dash_damage()
		direction *= Balance.SKILL_DASH_SPEED_MULT
	velocity = direction * Balance.PLAYER_SPEED * speed_mult

	move_and_slide()
	# 角色外观动画由 hero.gd 按速度自动驱动

	# Taking damage（不同怪物的接触伤害倍率不同，见 balance.gd 的 MOB_VARIANTS）
	var overlapping_mobs = %HurtBox.get_overlapping_bodies()
	if overlapping_mobs:
		var contact_total := 0.0
		for mob in overlapping_mobs:
			if "contact_damage" in mob:
				contact_total += mob.contact_damage
		stats.health = maxf(0.0, stats.health - CombatResolver.contact_damage(contact_total, delta))
		EventBus.player_state_changed.emit(self)
		%HealthBar.value = health
		if hurt_sound_cooldown <= 0.0:
			Audio.play("sfx.hurt", false, 1.0, 0.35)
			Juice.flash(self, Color(4, 0.8, 0.8))
			VFX.shake($Camera2D, 0.5)
			hurt_sound_cooldown = 0.6
		if health <= 0.0:
			health_depleted.emit()



func add_xp(amount: int) -> void:
	var leveled: bool = stats.add_xp(amount, Balance.diff("reward"))
	EventBus.player_state_changed.emit(self)
	if leveled:
		%HealthBar.value = health
		Audio.play("sfx.level_up", false, 1.0, 0.5)
		VFX.levelup_burst(global_position)
		leveled_up.emit()


func apply_upgrade(id: String) -> void:
	stats.apply_upgrade(id)
	%HealthBar.max_value = max_health
	%HealthBar.value = health
	EventBus.player_state_changed.emit(self)


func on_weapon_hit(pos: Vector2, exclude_id := 0) -> void:
	%ChainLightning.on_hit(pos, exclude_id)
