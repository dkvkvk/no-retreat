class_name WeaponPassiveBase
extends Area2D


func configure(_rank: int) -> void:
	pass


func evolve() -> void:
	pass


func deactivate() -> void:
	configure(0)
