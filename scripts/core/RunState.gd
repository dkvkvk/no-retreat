class_name RunState
extends RefCounted

var elapsed := 0.0
var kills := 0
var coins := 0
var boss_kills := 0
var weapon_drops := 0
var ended := false


func advance(delta: float) -> void:
	if not ended:
		elapsed += delta


func record_kill(boss: bool) -> void:
	kills += 1
	if boss:
		boss_kills += 1


func record_coins(amount: int, reward_multiplier: float) -> void:
	coins += int(round(amount * reward_multiplier))


func victory_reason() -> String:
	if elapsed >= Balance.SURVIVE_WIN_TIME:
		return "time"
	if boss_kills >= Balance.VICTORY_BOSS_KILLS:
		return "boss"
	return ""


func finish() -> bool:
	if ended:
		return false
	ended = true
	return true
