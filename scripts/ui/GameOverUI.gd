extends "res://scripts/ui/RunSummaryUI.gd"


func show_results(kills: int, survived: float, level: int, coins: int, flags: Dictionary, records: Dictionary) -> void:
	_present_summary(kills, survived, level, coins, flags, records)
