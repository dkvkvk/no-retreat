extends CanvasLayer


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_on_restart_button_pressed()


func _present_summary(kills: int, survived: float, level: int, coins: int, flags: Dictionary, records: Dictionary) -> void:
	var stats: Label = $Summary/Stats
	stats.text = "本夜　守夜 %d:%02d　斩妖 %d　修为 %d\n灵石 +%d（余额 %d）\n身份 %s　·　难度 %s\n最高　守夜 %d:%02d　斩妖 %d　修为 %d" % [
		int(survived) / 60, int(survived) % 60, kills, level, coins, int(records["coins"]),
		Characters.current_def().get("name", "?"), Balance.difficulty_def().get("name", "?"),
		int(records["best_time"]) / 60, int(records["best_time"]) % 60, records["best_kills"], records["best_level"],
	]
	if flags["time"] or flags["kills"] or flags["level"]:
		stats.text += "\n刷新纪录"
	var unlocks: Array = flags.get("unlocked", [])
	var achievements: Label = $Summary/Achievements
	achievements.visible = not unlocks.is_empty()
	achievements.text = "解锁成就　" + Achievements.names_of(unlocks)
	show()


func _on_restart_button_pressed() -> void:
	get_parent().leave(get_tree().current_scene.scene_file_path)


func _on_menu_button_pressed() -> void:
	get_parent().leave("res://main_menu.tscn")
