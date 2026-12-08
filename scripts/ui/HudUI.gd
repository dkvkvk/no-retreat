extends CanvasLayer

var _player: CharacterBody2D
var _status: Label
var _elapsed_second := -1
var _identity := ""


func bind_player(actor: CharacterBody2D, difficulty: Dictionary) -> void:
	_player = actor
	EventBus.player_state_changed.connect(_on_player_state_changed)
	EventBus.wave_changed.connect(_on_wave_changed)
	_status = Label.new()
	_status.position = Vector2(24.0, 372.0)
	_status.add_theme_font_size_override("font_size", 30)
	_status.add_theme_color_override("font_color", Color(0.85, 0.90, 0.81))
	_identity = "%s · %s" % [actor.character_name(), difficulty["name"]]
	_on_wave_changed(Balance.WAVES[0])
	add_child(_status)
	_on_player_state_changed(actor)


func refresh_run(state: RunState) -> void:
	var elapsed: int = int(state.elapsed)
	if elapsed != _elapsed_second:
		_elapsed_second = elapsed
		var left: int = maxi(0, int(Balance.SURVIVE_WIN_TIME) - elapsed)
		%TimeLabel.text = "守夜 %d:%02d　｜　黎明 %d:%02d" % [
			elapsed / 60, elapsed % 60, left / 60, left % 60,
		]
	%BossProgressLabel.text = "妖王 %d/%d" % [state.boss_kills, Balance.VICTORY_BOSS_KILLS]
	var hp_ratio: float = _player.health / _player.max_health
	var urgency: float = clampf((0.30 - hp_ratio) / 0.30, 0.0, 1.0) if hp_ratio > 0.0 else 0.0
	%LowHpWarning.color.a = urgency * (0.14 + 0.12 * absf(sin(Time.get_ticks_msec() / (160.0 - 60.0 * urgency))))


func update_kills(kills: int) -> void:
	%KillLabel.text = "斩妖 %d" % kills


func update_coins(coins: int) -> void:
	%CoinLabel.text = "灵石 %d" % coins


func _on_player_state_changed(actor: Node) -> void:
	if actor != _player:
		return
	%XPBar.max_value = _player.xp_to_next
	%XPBar.value = _player.xp
	%LevelLabel.text = "修为 %d" % _player.level


func _on_wave_changed(wave: Dictionary) -> void:
	var name: String = str(wave.get("name", ""))
	_status.text = "%s · %s" % [_identity, name]
