extends CharacterBody2D

signal died(source: String)  # source = 造成致命一击的法宝 id（空串 = 来源不明）

var variant := "slime"
var speed := 250.0
var health := 2
var xp_value := 1
var contact_damage := 1.0  # 玩家受击倍率，见 player.gd
# 每只怪锁定玩家周围一个随机偏移点 + 随机停止距离，
# 让怪物围成松散的一圈而不是叠进玩家坐标（软分离，不开物理互撞）
var attack_range := randf_range(22.0, 36.0)
var approach_offset := Vector2.from_angle(randf() * TAU) * randf_range(6.0, 26.0)
# 受击击退的当前速度（px/s），每帧摩擦衰减，数值见 balance.gd 的 KNOCKBACK_*
var _knockback := Vector2.ZERO
# 最后一次受伤的来源法宝 id（P6 精确斩妖归属）：死亡时随 died 信号带给 game.gd

# 穿墙与卡墙自愈（障碍在物理层 3，位值 4；见 chunk_map.gd）
const OBSTACLE_MASK := 4
const CONFIG = preload("res://scripts/autoload/ConfigDB.gd")
var _stuck_rules: Dictionary = CONFIG.value("enemies", "STUCK")
var _phasing := false             # 该变体天生穿墙（飞行的机械蝙蝠 / 妖王）
var _phase_timer := 0.0
var _stuck_check := 0.0
var _stuck_count := 0
var _last_dist := -1.0

# 专属能力（P6）：名字来自 balance.gd 的 MOB_VARIANTS["ability"]，数值全在 ABILITIES 表。
# 加能力 = ABILITIES 加一条 + _apply_ability() 加一个分支 + 对应触发点加一个调用。
var ability := ""
var breaks_walls := false         # 撞碎障碍（重甲兵）
var can_drop_loot := true         # 分裂出的子体为 false：不给任何收益，防经济膨胀
var _split_depth := 0             # 分裂代数，子体为 1（不再分裂）
var _break_cd := 0.0
var _abilities := EnemyAbilityController.new()
var _boss_ai: BossAiController
var is_boss := false

var player: CharacterBody2D
var map_system: ChunkMapSystem
# 受击/接触判定圆：随变体体型缩放，保证"看得见的身体才打得到"
@onready var _body_shape: CollisionShape2D = $CollisionShape2D


func _ready():
	if player == null:
		player = get_tree().get_first_node_in_group("run_player") as CharacterBody2D
	# 供链式闪电等 AoE 法宝快速索敌
	add_to_group("mobs")
	_abilities.windup.connect(_ability_windup)
	_abilities.dash_started.connect(_ability_dash_started)


func _ground_sprite() -> void:
	var visual: AnimatedSprite2D = %Slime
	var frame: Texture2D = visual.sprite_frames.get_frame_texture("walk", 0)
	%BossBar.offset_top = visual.position.y - frame.get_height() * visual.scale.y * 0.5 - 12.0
	%BossBar.offset_bottom = %BossBar.offset_top + 16.0


## 设置判定圆半径。必须 duplicate：mob.tscn 里 CircleShape2D 是共享资源，
## 直接改 radius 会让所有怪一起变（后生成的覆盖先生成的）。
func _set_hit_radius(r: float) -> void:
	var circle: CircleShape2D = _body_shape.shape.duplicate()
	circle.radius = r
	_body_shape.shape = circle


## 按变体名应用属性（数值定义在 balance.gd 的 MOB_VARIANTS）
func setup(variant_name: String) -> void:
	variant = variant_name
	var def: Dictionary = Balance.MOB_VARIANTS[variant_name]
	health = def["hp"]
	speed = randf_range(def["speed"][0], def["speed"][1])
	xp_value = def["xp"]
	contact_damage = def["contact"]
	# 碰撞圆按"身体"尺寸给，不跟整张精灵缩放：
	# 新素材很宽（蝙蝠展翼 54px、野兽 48px），若按包围盒缩放，
	# 判定圆会比看得见的身体大一圈——"没碰到却掉血"。
	_body_shape.scale = Vector2.ONE
	_set_hit_radius(def.get("hit_radius", 40.0))
	%Slime.modulate = Color.WHITE
	%Slime.set_variant(str(def["visual"]))
	_apply_phasing(bool(def.get("phasing", false)))
	ability = str(def.get("ability", ""))
	breaks_walls = ability == "break_walls"
	_break_cd = 0.0
	_abilities.configure(ability, randf_range(0.4, 1.6))
	_ground_sprite()


## 难度加成（P7）：刷怪方按当前难度给血量/接触伤害倍率。
## 必须在 setup()/setup_boss() 之后调用（那时 health/contact_damage 才是最终值）。
func apply_difficulty(hp_mult: float, damage_mult: float) -> void:
	health = maxi(1, int(round(float(health) * hp_mult)))
	contact_damage *= damage_mult
	if is_boss and has_node("%BossBar"):
		%BossBar.max_value = health
		%BossBar.value = health


## 升格为妖王（P4）：属性覆盖 + 头顶血条。hp_bonus 为按斩妖数递增的血量。
func setup_boss(hp_bonus: int) -> void:
	is_boss = true
	setup("tank")  # 回退贴图：重甲兵放大染色
	health = Balance.BOSS_BASE_HP + hp_bonus
	speed = Balance.BOSS_SPEED
	xp_value = Balance.BOSS_XP
	contact_damage = Balance.BOSS_CONTACT
	_body_shape.scale = Vector2.ONE
	_set_hit_radius(Balance.BOSS_HIT_RADIUS)
	%Slime.set_variant(str(ConfigDB.value("enemies", "BOSS_VISUAL")))
	%Slime.modulate = Color.WHITE
	_apply_phasing(true)
	ability = ""
	breaks_walls = false
	_ground_sprite()
	_boss_ai = BossAiController.new()
	_boss_ai.windup.connect(_boss_windup)
	_boss_ai.dash_started.connect(func() -> void: Audio.play("sfx.hurt", false, 0.7, 0.15))
	%BossBar.max_value = health
	%BossBar.value = health
	%BossBar.show()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player) or health <= 0:
		return
	# 防护：坐标一旦非有限值（物理求解器极端情况的自愈），传回战场随机点
	if not is_finite(global_position.x) or not is_finite(global_position.y):
		global_position = player.global_position + Vector2.from_angle(randf() * TAU) * 600.0
		velocity = Vector2.ZERO
		return

	var to_player: Vector2 = player.global_position - global_position
	if is_boss:
		velocity = _boss_ai.update(delta, to_player, speed)
		if _boss_ai.phase == BossAiController.Phase.DASH:
			_smash_around(Balance.BOSS_BREAK_RADIUS, delta)
	else:
		_update_stuck(delta)
		var to_target: Vector2 = to_player + approach_offset
		var distance: float = to_target.length()
		var chase: Vector2 = to_target.normalized() * speed if is_finite(distance) and distance > attack_range else Vector2.ZERO
		velocity = _abilities.update(delta, to_player, speed, chase)
	move_and_slide()
	%Slime.follow_velocity(velocity.x, delta)
	if breaks_walls:
		_smash_walls(delta)
	# 击退位移叠加在行走之上，指数式衰减回正
	position += _knockback * delta
	_knockback = _knockback.move_toward(Vector2.ZERO, Balance.KNOCKBACK_FRICTION * delta)


## 设置穿墙开关：穿墙时碰撞 mask 归零（能穿墙 = 不与障碍层交互）
func _apply_phasing(on: bool) -> void:
	_phasing = on
	_phase_timer = 0.0
	_stuck_count = 0
	_last_dist = -1.0
	collision_mask = 0 if on else OBSTACLE_MASK


## 卡墙自愈：地面怪被障碍挡住、又连续一段时间没能靠近玩家时，短暂穿墙脱困。
## 没有它的话，随机拼接出的房间外墙会把怪永远挡在墙后，场上的怪只会越堆越多。
func _update_stuck(delta: float) -> void:
	if _phasing:
		return
	if _phase_timer > 0.0:
		_phase_timer -= delta
		if _phase_timer <= 0.0:
			collision_mask = OBSTACLE_MASK
		return
	_stuck_check -= delta
	if _stuck_check > 0.0:
		return
	_stuck_check = float(_stuck_rules["interval"])
	var dist: float = global_position.distance_to(player.global_position)
	# 已经贴到玩家身边的不算卡住（贴身时距离本来就不再缩短）
	if dist <= attack_range * 3.0:
		_stuck_count = 0
		_last_dist = dist
		return
	if _last_dist >= 0.0 and dist > _last_dist - float(_stuck_rules["min_progress"]):
		_stuck_count += 1
		if _stuck_count >= int(_stuck_rules["checks"]):
			_stuck_count = 0
			_phase_timer = float(_stuck_rules["phase_time"])
			collision_mask = 0
	else:
		_stuck_count = 0
	_last_dist = dist


func _ability_windup(tint: Color, duration: float, ring_radius: float) -> void:
	%Slime.flash(tint, duration)
	if ring_radius > 0.0:
		VFX.warning_ring(global_position, ring_radius, VFX.C_RED, duration + 0.05)


func _ability_dash_started(direction: Vector2) -> void:
	VFX.impact(global_position, direction, VFX.C_RED, true)
	Audio.play("sfx.hurt", false, 1.5, 0.12)


## 重甲兵能力：撞到瓦片障碍就把它打掉，给后面的怪开路
func _smash_walls(delta: float) -> void:
	_break_cd = maxf(0.0, _break_cd - delta)
	if _break_cd > 0.0 or map_system == null:
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var layer := col.get_collider() as TileMapLayer
		if layer == null:
			continue
		var point: Vector2 = col.get_position()
		if not map_system.break_at_contact(layer, point, col.get_normal()):
			continue
		_break_cd = float(Balance.ABILITIES["break_walls"]["cd"])
		VFX.impact(point, -col.get_normal(), VFX.C_ORANGE, true)
		VFX.burst(point, 7, Color(0.62, 0.46, 0.32), 190.0, 0.5, "smoke", 2.2, 420.0)
		Audio.play("sfx.hit", false, 0.7, 0.25)
		# 撞碎瓦片是"沿途逐格"的重复事件，量级压低（否则冲锋时每帧都在震）
		VFX.shake(player.get_node("Camera2D"), 0.12)
		return


## 妖王能力：把以自己为中心、半径内的瓦片全部撞碎
func _smash_around(radius: float, delta: float) -> void:
	_break_cd = maxf(0.0, _break_cd - delta)
	if _break_cd > 0.0 or map_system == null:
		return
	_break_cd = Balance.BOSS_BREAK_CD
	if map_system.break_in_radius(global_position, radius) > 0:
		VFX.burst(global_position, 10, Color(0.62, 0.46, 0.32), 260.0, 0.6, "smoke", 2.6, 420.0)
		VFX.shake(player.get_node("Camera2D"), 0.18)


## 百足虫能力 · 断而不僵：死亡时分裂成更小更快的子体。
## 子体不再分裂、不掉经验/灵石/材料/法宝（否则经验与掉落经济会成倍膨胀）。
func _split() -> void:
	if ability != "split" or _split_depth >= 1:
		return
	var cfg: Dictionary = Balance.ABILITIES["split"]
	if get_tree().get_nodes_in_group("mobs").size() >= int(cfg["max_mobs"]):
		return
	var scene: PackedScene = load("res://mob.tscn")
	var count: int = int(cfg["count"])
	var child_hp: int = maxi(1, int(round(float(Balance.MOB_VARIANTS[variant]["hp"]) * float(cfg["hp_ratio"]))))
	for i in count:
		var child: CharacterBody2D = scene.instantiate()
		child.player = player
		child.map_system = map_system
		get_parent().add_child(child)
		child.global_position = global_position + Vector2.from_angle(TAU * float(i) / float(count) + randf()) * 24.0
		child.setup(variant)
		child.setup_split(float(cfg["scale"]), child_hp, _split_depth + 1)
	VFX.burst(global_position, 8, VFX.C_GREEN, 200.0, 0.5, "spark", 1.8, 200.0)
	Juice.damage_number(get_parent(), global_position + Vector2(0, -70), "溃分",
		{"color": Color(0.6, 1.0, 0.85), "scale": 1.2})


## 由父体在死亡时调用：变小变快、血量重设、标记不再分裂且不掉收益。
## 注意：判定圆不用改——节点的 scale 缩小后，碰撞形状会跟着一起缩。
func setup_split(scale_mult: float, hp: int, depth: int) -> void:
	%Slime.apply_size_multiplier(scale_mult)
	var circle := _body_shape.shape as CircleShape2D
	_set_hit_radius(circle.radius * scale_mult)
	health = hp
	speed *= float(Balance.ABILITIES["split"]["speed_mult"])
	_split_depth = depth
	can_drop_loot = false
	xp_value = 0
	Juice.pop(%Slime, 1.3, 0.2)
	_ground_sprite()


func _boss_windup(duration: float) -> void:
	%Slime.flash(Color(1.0, 0.8, 0.57), duration)
	VFX.warning_ring(global_position, Balance.BOSS_CHARGE_SPEED_MULT * 62.0, VFX.C_RED, duration + 0.2)


func take_damage(amount := 1, knockback := Vector2.ZERO, source := "", triggers_chain := true) -> void:
	var hit: Dictionary = CombatResolver.enemy_hit(health, amount, _knockback, knockback, is_boss, source)
	if hit.is_empty():
		return
	health = int(hit["health"])
	_knockback = hit["knockback"]
	%Slime.play_hurt()
	Audio.play("sfx.hit", false, randf_range(0.9, 1.1), 0.3)
	%Slime.flash()
	Juice.damage_number(get_parent(), global_position + Vector2(0, -48), amount)
	# 命中爆点：火花朝击退反方向溅；重击（>=5 伤害）更夸张
	VFX.impact(global_position, knockback, _fx_color(), amount >= 5)
	if is_boss:
		%BossBar.value = health
	if triggers_chain and not source.is_empty():
		EventBus.weapon_hit.emit(global_position, get_instance_id())
	if bool(hit["lethal"]):
		var lethal_source: String = str(hit["source_weapon_id"])
		died.emit(lethal_source)
		EventBus.enemy_killed.emit(self, lethal_source, is_boss)
		Audio.play("sfx.enemy_die", true, randf_range(0.9, 1.1), 0.15)
		VFX.shake(player.get_node("Camera2D"), 0.35)
		VFX.hitstop(Balance.HITSTOP_MOB_DEATH)
		drop_xp_gem()
		drop_coins()
		drop_weapon()
		drop_materials()
		if is_boss:
			drop_chest()
		VFX.explosion(global_position, 260.0 if is_boss else 90.0, _fx_color())
		_split()
		if is_boss:
			VFX.screen_flash(VFX.C_RED, 0.34, 0.4)
			VFX.shake(player.get_node("Camera2D"), 0.9)
		queue_free()


func drop_xp_gem():
	var value: int = LootDirector.experience(xp_value, can_drop_loot)
	if value == 0:
		return
	var gem = preload("res://xp_gem.tscn").instantiate()
	gem.value = value
	if xp_value >= 5:
		gem.scale = Vector2(1.3, 1.3)  # 大额经验宝石更大只
	get_parent().add_child(gem)
	gem.global_position = global_position
	EventBus.loot_spawned.emit(gem, "xp")


## 按变体概率掉灵石（P2 局外经济），散落成小圈避免叠成一枚
func drop_coins():
	if not can_drop_loot:
		return
	for i in LootDirector.roll_coins(variant, randf()):
		var coin = preload("res://coin.tscn").instantiate()
		get_parent().add_child(coin)
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(4.0, 20.0)
		coin.global_position = global_position + offset
		EventBus.loot_spawned.emit(coin, "coin")


## 妖王死亡必掉宝箱（P4）
## 材料与神通残卷掉落（P6）：材料按概率掉，神通残卷稀有。
## 妖王一次给较多材料。
func drop_materials() -> void:
	if not can_drop_loot:
		return
	var rewards: Dictionary = LootDirector.roll_materials(is_boss, randf(), randf(), randf())
	for material: String in ["scrap", "crystal"]:
		for i in int(rewards[material]):
			_drop_pickup("material", material)
	if int(rewards["book"]) > 0:
		_drop_pickup("book", "")


func _drop_pickup(kind: String, mat: String) -> void:
	var p = preload("res://pickup_drop.tscn").instantiate()
	get_parent().add_child(p)
	p.global_position = global_position + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 22.0)
	p.setup(kind, mat)
	EventBus.loot_spawned.emit(p, kind)


## 法宝掉落（P6）：普通怪小概率，妖王必掉。地上生成 weapon_drop，走近按 F 拾取。
func drop_weapon() -> void:
	if not can_drop_loot:
		return
	var game: Node = get_parent()
	var pity: bool = game.has_method("weapon_pity_ready") and game.weapon_pity_ready()
	if not LootDirector.roll_weapon(is_boss, pity, randf()):
		return
	# 地上同时最多留 WEAPON_DROP_MAX_GROUND 把，超了回收最早的一把（防满地掉落物、也防节点堆积）
	var live: Array = get_tree().get_nodes_in_group("weapon_drops")
	var excess: int = live.size() - Balance.WEAPON_DROP_MAX_GROUND + 1
	for i in maxi(excess, 0):
		if i < live.size():
			live[i].queue_free()
	var ids: Array = []
	for w in Weapons.LIST:
		ids.append(w["id"])
	var drop = preload("res://weapon_drop.tscn").instantiate()
	get_parent().add_child(drop)
	var drop_pos := global_position + Vector2(randf_range(-16, 16), randf_range(-16, 16))
	# 开局把法宝掉在玩家附近：本命飞剑是远程武器，妖常死在 400~1300px 外，
	# 首把法宝掉那么远等于没掉（机器人会笔直穿过妖群去捡 -> 1/3 的开局就这么死）。
	if player != null and game != null and "run_time" in game and float(game.run_time) < Balance.WEAPON_DROP_NEAR_TIME:
		drop_pos = player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(90.0, Balance.WEAPON_DROP_NEAR_RADIUS)
	drop.global_position = drop_pos
	drop.setup(ids[randi() % ids.size()])
	if "state" in game:
		game.state.weapon_drops += 1
	EventBus.loot_spawned.emit(drop, "weapon")


func drop_chest():
	var chest = preload("res://chest.tscn").instantiate()
	get_parent().add_child(chest)
	chest.global_position = global_position
	EventBus.loot_spawned.emit(chest, "chest")


## 该怪的特效配色：妖王赤红，其余按变体区分（百足虫惨绿 / 蝙蝠紫 / 重甲钢蓝 / 野兽猩红）
func _fx_color() -> Color:
	if is_boss:
		return Color(1.0, 0.42, 0.35)
	match variant:
		"runner":
			return Color(0.78, 0.6, 1.0)
		"tank":
			# 蛮石傀：苔青 + 铜锈符光（往"器物"上靠，别用脏色）
			return Color(0.66, 0.88, 0.72)
		"elite":
			return Color(1.0, 0.5, 0.45)
		_:
			# 百足虫：琥珀绿（墨玉甲节 + 琥珀足尖；红色一律留给"危险"）
			return Color(0.78, 0.92, 0.5)
