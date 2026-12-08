extends Node

var _player: CharacterBody2D
var _components: Dictionary
var _strategies: Dictionary


func initialize(player: CharacterBody2D, components: Dictionary) -> void:
	_player = player
	_components = components
	_strategies = {
		"shuriken_burst": _cast_shuriken_burst,
		"blade_storm": _cast_blade_storm,
		"sunburst": _cast_sunburst,
		"thunder": _cast_thunder,
		"dash_blade": _cast_dash_blade,
		"ring_release": _cast_ring_release,
		"fire_field": _cast_fire_field,
		"charge_storm": _cast_charge_storm,
		"pierce_shuttle": _cast_pierce_shuttle,
		"detonate_all": _cast_detonate_all,
		"inferno_ring": _cast_inferno_ring,
		"storm_volley": _cast_storm_volley,
		"whirlwind_volley": _cast_whirlwind_volley,
		"thunder_net": _cast_thunder_net,
	}


func execute(id: String, source: String) -> void:
	var strategy: Callable = _strategies.get(id, Callable())
	if strategy.is_valid():
		strategy.call(source)



func _cast_shuriken_burst(source: String) -> void:
	VFX.shockwave(_player.global_position, 210.0, VFX.C_CYAN, 0.3, 6.0)
	VFX.burst(_player.global_position, 10, VFX.C_CYAN, 380.0, 0.5, "star", 1.8, 160.0)
	VFX.screen_flash(VFX.C_CYAN, 0.10, 0.14)
	_shuriken_burst(source)


func _cast_blade_storm(source: String) -> void:
	VFX.spin_slash(_player.global_position, Balance.SKILL_BLADE_RADIUS, VFX.C_CYAN, 6, 0.5)
	VFX.shockwave(_player.global_position, Balance.SKILL_BLADE_RADIUS, VFX.C_WHITE, 0.32, 7.0)
	_hit_all_in_radius(Balance.SKILL_BLADE_RADIUS, Balance.SKILL_BLADE_DAMAGE, source)


func _cast_sunburst(source: String) -> void:
	VFX.shockwave(_player.global_position, Balance.SKILL_AURA_RADIUS, VFX.C_GOLD, 0.45, 10.0, true)
	VFX.shockwave(_player.global_position, Balance.SKILL_AURA_RADIUS * 0.6, VFX.C_ORANGE, 0.3, 6.0)
	VFX.burst(_player.global_position, 16, VFX.C_GOLD, 420.0, 0.7, "star", 2.0, 120.0)
	VFX.screen_flash(VFX.C_GOLD, 0.26, 0.26)
	_hit_all_in_radius(Balance.SKILL_AURA_RADIUS, Balance.SKILL_AURA_DAMAGE, source)


func _cast_thunder(source: String) -> void:
	VFX.shockwave(_player.global_position, Balance.SKILL_AURA_RADIUS, VFX.C_BLUE, 0.4, 8.0)
	VFX.screen_flash(VFX.C_BLUE, 0.30, 0.22)
	_components["chain_lightning"].cast_ultimate(source)


func _cast_dash_blade(source: String) -> void:
	_player.begin_dash(source)
	VFX.shockwave(_player.global_position, 130.0, VFX.C_CYAN, 0.26, 6.0)
	VFX.slash_arc(_player.global_position, _player.velocity.angle(), 78.0, VFX.C_CYAN, 0.22, 1.9)
	VFX.trail(_player, VFX.C_CYAN, 16.0, 14, 0.22)
	Audio.play("sfx.shoot", false, 0.75, 0.3)


func _cast_ring_release(source: String) -> void:
	_components["orbit_blade"].release_blades(Balance.SKILL_RING_DAMAGE + _player.bullet_damage - 1, source)
	VFX.spin_slash(_player.global_position, Balance.ORBIT_BLADE_RADIUS + 40.0, VFX.C_GOLD, 5, 0.4)
	VFX.shockwave(_player.global_position, Balance.ORBIT_BLADE_RADIUS + 60.0, VFX.C_GOLD, 0.3, 7.0)
	VFX.burst(_player.global_position, 8, VFX.C_GOLD, 320.0, 0.45, "spark", 1.8, 420.0)


func _cast_fire_field(source: String) -> void:
	VFX.shockwave(_player.global_position, Balance.SKILL_FIRE_RADIUS * 0.8, VFX.C_ORANGE, 0.3, 6.0)
	_spawn_fire_field(Balance.SKILL_FIRE_DAMAGE, Balance.SKILL_FIRE_RADIUS, source)


func _cast_charge_storm(_source: String) -> void:
	VFX.shockwave(_player.global_position, 150.0, VFX.C_BLUE, 0.35, 6.0, true)
	VFX.shockwave(_player.global_position, 90.0, VFX.C_CYAN, 0.25, 4.0)
	VFX.burst(_player.global_position, 10, VFX.C_BLUE, 300.0, 0.5, "spark", 1.8, -60.0)
	VFX.screen_flash(VFX.C_BLUE, 0.14, 0.16)
	_components["chain_lightning"].overcharge()


func _cast_pierce_shuttle(_source: String) -> void:
	_components["boomerang"].cast_pierce()
	VFX.trail(_components["boomerang"], VFX.C_GOLD, 14.0, 12, 0.2)
	VFX.shockwave(_player.global_position, 120.0, VFX.C_GOLD, 0.24, 6.0)


func _cast_detonate_all(_source: String) -> void:
	_components["mine"].detonate_all()
	VFX.shockwave(_player.global_position, 200.0, VFX.C_ORANGE, 0.35, 8.0, true)
	VFX.burst(_player.global_position, 12, VFX.C_GOLD, 400.0, 0.55, "star", 1.8, 300.0)
	VFX.screen_flash(VFX.C_ORANGE, 0.16, 0.2)


func _cast_inferno_ring(source: String) -> void:
	_components["orbit_blade"].release_blades(Balance.SKILL_FUSION_INFERNO_DAMAGE + _player.bullet_damage - 1, source)
	_spawn_fire_field(Balance.SKILL_FIRE_DAMAGE + 2, Balance.SKILL_FIRE_RADIUS * 1.3, source)
	VFX.shockwave(_player.global_position, Balance.ORBIT_BLADE_RADIUS + 90.0, VFX.C_ORANGE, 0.36, 9.0)
	VFX.screen_flash(VFX.C_ORANGE, 0.22, 0.24)


func _cast_storm_volley(source: String) -> void:
	_shuriken_burst(source)
	_components["chain_lightning"].cast_ultimate(source)
	VFX.thunder_strike(_player.global_position + Vector2(-60, -10), VFX.C_BLUE)
	VFX.thunder_strike(_player.global_position + Vector2(60, 10), VFX.C_BLUE)
	VFX.screen_flash(VFX.C_BLUE, 0.24, 0.22)


func _cast_whirlwind_volley(_source: String) -> void:
	VFX.shockwave(_player.global_position, 240.0, VFX.C_CYAN, 0.34, 7.0)
	VFX.burst(_player.global_position, 14, VFX.C_CYAN, 460.0, 0.6, "star", 1.6, 200.0)
	VFX.screen_flash(VFX.C_CYAN, 0.14, 0.18)
	_components["boomerang"].cast_ultimate()


func _cast_thunder_net(_source: String) -> void:
	VFX.shockwave(_player.global_position, Balance.SKILL_THUNDERNET_RADIUS + 60.0, VFX.C_GOLD, 0.4, 9.0, true)
	for _i in 4:
		var _a: float = TAU * float(_i) / 4.0 + PI * 0.25
		VFX.thunder_strike(_player.global_position + Vector2.RIGHT.rotated(_a) * Balance.SKILL_THUNDERNET_RADIUS * 0.55, VFX.C_GOLD)
	VFX.screen_flash(VFX.C_GOLD, 0.18, 0.2)
	_components["mine"].cast_ultimate()


func _shuriken_burst(source: String) -> void:
	const BULLET = preload("res://bullet_2d.tscn")
	var n: int = Balance.SKILL_SHURIKEN_COUNT
	for i in n:
		var b: Area2D = BULLET.instantiate()
		b.source = source
		b.damage = _components["shuriken"].bullet_damage_now() + Balance.SKILL_SHURIKEN_DAMAGE_BONUS
		b.global_position = _player.global_position
		b.rotation = TAU * i / float(n)
		_player.get_parent().add_child(b)
		VFX.trail(b, VFX.C_CYAN, 9.0, 10, 0.16)


func _spawn_fire_field(dmg: int, radius: float, src: String) -> void:
	var f: Area2D = preload("res://fire_field.tscn").instantiate()
	f.global_position = _player.global_position
	f.damage = dmg
	f.radius = radius
	f.source = src
	_player.get_parent().add_child(f)


func _hit_all_in_radius(radius: float, damage: int, source := "") -> void:
	var hit := 0
	for mob in get_tree().get_nodes_in_group("mobs"):
		if not is_instance_valid(mob) or not (mob is Node2D):
			continue
		if _player.global_position.distance_to(mob.global_position) <= radius:
			mob.call_deferred("take_damage", damage, Vector2.ZERO, source)
			# 命中爆点最多画 10 个，避免一次打 40 只怪时刷屏
			if hit < 10:
				VFX.impact(mob.global_position, mob.global_position - _player.global_position, VFX.C_GOLD)
			hit += 1
	if hit > 0:
		VFX.shake(_player.get_node("Camera2D"), 0.4)
