extends Node

signal player_state_changed(player: Node)
signal enemy_killed(enemy: Node, source_weapon_id: String, boss: bool)
signal weapon_hit(position: Vector2, enemy_instance_id: int)
signal wave_changed(wave: Dictionary)
signal boss_spawned(boss: Node)
signal loot_spawned(drop: Node, category: String)
signal loadout_changed(player: Node)
signal skill_cast(player: Node, slot: int, skill_id: String)
signal settings_changed
signal run_ended(won: bool, reason: String)
