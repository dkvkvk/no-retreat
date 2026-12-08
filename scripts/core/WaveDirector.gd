class_name WaveDirector
extends RefCounted

var wave: Dictionary = Balance.WAVES[0]
var boss_remaining: float = Balance.BOSS_FIRST_DELAY
var difficulty: Dictionary


func _init(difficulty_definition: Dictionary = {}) -> void:
	difficulty = difficulty_definition if not difficulty_definition.is_empty() else Balance.DIFFICULTIES[0]


func update_wave(elapsed: float) -> bool:
	var next: Dictionary = Balance.current_wave(elapsed)
	if next == wave:
		return false
	wave = next
	return true


func spawn_interval() -> float:
	return float(wave["spawn"]) * multiplier("spawn")


func multiplier(stat: String) -> float:
	return float(difficulty.get(stat, 1.0))


func advance_boss(delta: float) -> bool:
	if boss_remaining <= 0.0:
		return false
	boss_remaining -= delta
	return boss_remaining <= 0.0


func defeated_boss() -> void:
	boss_remaining = Balance.BOSS_INTERVAL


func boss_bonus(bosses_defeated: int) -> int:
	return bosses_defeated * Balance.BOSS_HP_PER_KILL
