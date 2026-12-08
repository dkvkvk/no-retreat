extends Node2D

const MOB_SCENE = preload("res://mob.tscn")

var state := RunState.new()
var waves: WaveDirector
var pauses := PauseStack.new()

var kill_count: int:
	get: return state.kills
var run_time: float:
	get: return state.elapsed
var run_coins: int:
	get: return state.coins
var boss_kill_count: int:
	get: return state.boss_kills
var _boss_timer: float:
	get: return waves.boss_remaining
	set(value): waves.boss_remaining = value

var _probe_n := 0
var _probe_sum := 0.0
var _probe_max := 0.0
var _probe_over4 := 0
var _probe_over10 := 0
var _probe_frozen := 0
var _probe_fps_sum := 0.0
var _probe_fps_min := 0.0
var _chunk_map: ChunkMapSystem

@onready var player: CharacterBody2D = $Player


func _ready() -> void:
	waves = WaveDirector.new(Balance.difficulty_def())
	pauses.changed.connect(_set_paused)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	$HUD.bind_player(player, waves.difficulty)
	$Ground.texture = AssetRegistry.get_texture("ground.mountain_stone")
	$Ground.scale = AssetRegistry.compute_world_scale("ground.mountain_stone")
	$GameOver/Bg.texture = AssetRegistry.get_texture("bg.gameover")
	$VictoryUI/Bg.texture = AssetRegistry.get_texture("bg.victory")
	Audio.play_music("bgm.battle")
	# 占位文字可能与 balance.gd 脱节（改胜利线时漏改场景）——启动即按常量刷一遍
	%BossProgressLabel.text = "妖王 0/%d" % Balance.VICTORY_BOSS_KILLS
	player.leveled_up.connect(_on_player_leveled_up)
	_chunk_map = ChunkMapSystem.new()
	_chunk_map.player = player
	add_child(_chunk_map)
	# 触屏操作（P2b）：只有真有触摸时才存在，桌面键鼠下自毁（不抢输入）
	add_child(preload("res://scripts/ui/TouchControlsUI.gd").new())
	# 首个刷怪间隔按难度（之后每次超时都会刷新）
	$Timer.wait_time = waves.spawn_interval()
	# 掉落指示（优化）：法宝掉落/藏宝匣在视野外时，屏幕边缘画金色箭头
	add_child(preload("res://scripts/ui/DropIndicatorUI.gd").new())
	# P8 武器随角色：不再弹"选法宝"面板，直接按身份发牌（本命飞剑到起手等级 + 签名法宝）
	player.apply_character_signature()


func _process(delta: float) -> void:
	state.advance(delta)
	$HUD.refresh_run(state)
	# 无限草地：地面按贴图尺寸的整数倍跟随玩家，花纹无缝衔接
	$Ground.global_position = player.global_position.snapped(AssetRegistry.cell_size("ground.mountain_stone") * $Ground.scale)
	# 环境光尘：发射区跟随玩家，粒子本体留在世界坐标，走动时视野内始终有浮尘
	$Ambient.global_position = player.global_position
	if waves.advance_boss(delta):
		_spawn_boss()
	var reason: String = state.victory_reason()
	if not reason.is_empty():
		_finish(true, reason)
	if OS.get_environment("MS_FEEL_PROBE") == "1":
		_feel_probe()


## 手感探针（开发用）：每 120 帧汇报一次"相机抖动强度分布 + 定帧冻结比例"。
## 调抖动/hitstop 时用它对比前后，别靠感觉（见 HANDOVER §3）。
func _feel_probe() -> void:
	var cam = player.get_node_or_null("Camera2D")
	if cam == null:
		return
	_probe_n += 1
	var off: float = cam.offset.length()
	_probe_sum += off
	_probe_max = maxf(_probe_max, off)
	if _probe_fps_min <= 0.0 or Engine.get_frames_per_second() < _probe_fps_min:
		_probe_fps_min = Engine.get_frames_per_second()
	_probe_fps_sum += Engine.get_frames_per_second()
	if off > 4.0:
		_probe_over4 += 1
	if off > 10.0:
		_probe_over10 += 1
	if Engine.time_scale < 1.0:
		_probe_frozen += 1
	if _probe_n % 120 == 0:
		print("FEELSTAT frames=%d mean=%.2f max=%.2f over4=%.0f%% over10=%.0f%% frozen=%.0f%% mobs=%d fps=%.0f(min %.0f) fx=%d" % [
			_probe_n, _probe_sum / float(_probe_n), _probe_max,
			100.0 * float(_probe_over4) / float(_probe_n),
			100.0 * float(_probe_over10) / float(_probe_n),
			100.0 * float(_probe_frozen) / float(_probe_n),
			get_tree().get_nodes_in_group("mobs").size(),
			_probe_fps_sum / float(_probe_n), _probe_fps_min,
			get_tree().get_nodes_in_group("fx").size()])
		_probe_n = 0
		_probe_sum = 0.0
		_probe_max = 0.0
		_probe_over4 = 0
		_probe_over10 = 0
		_probe_frozen = 0
		_probe_fps_sum = 0.0
		_probe_fps_min = 0.0


func weapon_pity_ready() -> bool:
	return LootDirector.weapon_pity_ready(state.elapsed, state.kills, state.weapon_drops)


func spawn_mob() -> void:
	var enemy: CharacterBody2D = _new_enemy()
	enemy.setup(Balance.pick_variant(waves.wave))
	enemy.apply_difficulty(waves.multiplier("mob_hp"), waves.multiplier("mob_damage"))


func _new_enemy() -> CharacterBody2D:
	%PathFollow2D.progress_ratio = randf()
	var enemy: CharacterBody2D = MOB_SCENE.instantiate()
	enemy.global_position = %PathFollow2D.global_position
	enemy.player = player
	enemy.map_system = _chunk_map
	add_child(enemy)
	return enemy


func _on_timer_timeout() -> void:
	if waves.update_wave(state.elapsed):
		EventBus.wave_changed.emit(waves.wave)
	$Timer.wait_time = waves.spawn_interval()
	spawn_mob()


func _on_enemy_killed(enemy: Node, source: String, boss: bool) -> void:
	if enemy.get_parent() != self or not enemy.can_drop_loot or state.ended:
		return
	state.record_kill(boss)
	player.add_kill_credit(source)
	if boss:
		waves.defeated_boss()
	$HUD.update_kills(state.kills)


func add_run_coins(amount: int) -> void:
	if state.ended:
		return
	state.record_coins(amount, waves.multiplier("reward"))
	$HUD.update_coins(state.coins)


func _spawn_boss() -> void:
	var boss: CharacterBody2D = _new_enemy()
	boss.setup_boss(waves.boss_bonus(state.boss_kills))
	boss.apply_difficulty(waves.multiplier("mob_hp"), waves.multiplier("mob_damage"))
	EventBus.boss_spawned.emit(boss)
	_show_boss_warn()


func _set_paused(value: bool) -> void:
	get_tree().paused = value


func leave(path: String) -> void:
	Fader.fade_to_scene(path)


func _show_boss_warn() -> void:
	Audio.play("sfx.game_over", false, 1.4, 0.3)
	%BossWarnLabel.modulate.a = 1.0
	%BossWarnLabel.show()
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(%BossWarnLabel, "modulate:a", 0.0, 0.8)


func _on_player_leveled_up():
	%LevelUpUI.present(player)


func _on_player_health_depleted() -> void:
	_finish(false, "defeat")


func _finish(won: bool, reason: String) -> void:
	if not state.finish():
		return
	pauses.push(&"results")
	$HUD.hide()
	for layer: Node in get_tree().get_nodes_in_group("touch_input"):
		layer.hide()
	var ids: Array[String] = []
	var rank := 0
	for weapon: Dictionary in player.weapons:
		ids.append(str(weapon["id"]))
		rank = maxi(rank, int(weapon["level"]))
	var flags: Dictionary = SaveGame.submit_run(kill_count, run_time, player.level, run_coins, {
		"win": won, "boss": boss_kill_count, "weapons": ids, "max_weapon_level": rank,
		"character": Characters.current_id(),
	})
	var records: Dictionary = SaveGame.load_records()
	if won:
		Audio.play("sfx.pickup", false, 1.0, 0.6)
		%VictoryUI.show_victory(kill_count, run_time, player.level, run_coins, reason, flags, records)
	else:
		Audio.play("sfx.game_over", false, 1.0, 0.5)
		%GameOver.show_results(kill_count, run_time, player.level, run_coins, flags, records)
	EventBus.run_ended.emit(won, reason)
