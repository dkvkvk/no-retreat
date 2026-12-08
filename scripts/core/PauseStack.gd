class_name PauseStack
extends RefCounted

signal changed(paused: bool)

var _reasons: Dictionary


func push(reason: StringName) -> void:
	var was_paused: bool = is_paused()
	_reasons[reason] = int(_reasons.get(reason, 0)) + 1
	if not was_paused:
		changed.emit(true)


func pop(reason: StringName) -> void:
	if not _reasons.has(reason):
		return
	var count: int = int(_reasons[reason])
	if count == 1:
		_reasons.erase(reason)
	else:
		_reasons[reason] = count - 1
	if not is_paused():
		changed.emit(false)


func is_paused() -> bool:
	return not _reasons.is_empty()


func clear() -> void:
	if is_paused():
		_reasons.clear()
		changed.emit(false)
