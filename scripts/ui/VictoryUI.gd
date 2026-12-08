extends "res://scripts/ui/RunSummaryUI.gd"


func show_victory(kills: int, survived: float, level: int, coins: int, reason: String, flags: Dictionary, records: Dictionary) -> void:
	if reason == "boss":
		%ReasonLabel.text = "斩灭 %d 尊妖王，妖潮退散" % Balance.VICTORY_BOSS_KILLS
	else:
		%ReasonLabel.text = "坚守至黎明，妖潮退散"
	_present_summary(kills, survived, level, coins, flags, records)
