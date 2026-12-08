extends SceneTree

const FRAMES := 300
const BATTLE := "res://survivors_game.tscn"
const DROP := "res://weapon_drop.tscn"

var _seen_kills := 0
var _seen_bosses := 0
var _failures: Array[String]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(341)
	var tree: Node = root.get_node("EventBus")
	tree.enemy_killed.connect(func(_enemy: Node, _source: String, _boss: bool) -> void: _seen_kills += 1)
	tree.boss_spawned.connect(func(_boss: Node) -> void: _seen_bosses += 1)
	if change_scene_to_file(BATTLE) != OK:
		printerr("SMOKE FAIL: battle scene could not load")
		quit(1)
		return
	await scene_changed
	var session: Node = current_scene
	var player: CharacterBody2D = session.player
	_expect(not paused and player.has_weapon("shuriken"), "battle starts immediately with a sword")
	_expect(session.get_node("HUD").layer == 10 and session.get_node("InventoryUI").layer == 25 and session.get_node("GameOver").layer == 30, "UI render layers")
	var camera: Camera2D = player.get_node("Camera2D")
	player.max_health = 1e6
	player.health = 1e6
	session.spawn_mob()
	session._spawn_boss()
	var boss: CharacterBody2D
	for enemy: Node in get_nodes_in_group("mobs"):
		enemy.global_position = player.global_position + Vector2(200, 80)
		if enemy.is_boss:
			boss = enemy
	_replacement(session, player)
	player.call_deferred("add_xp", player.xp_to_next)
	await process_frame
	var level: CanvasLayer = session.get_node("LevelUpUI")
	_expect(paused and level.visible, "level up pauses and presents choices")
	level._choose(0)
	_expect(not paused, "choosing an upgrade resumes simulation")
	player.cast_skill(0)
	for frame in FRAMES:
		if frame == 25 and is_instance_valid(boss):
			boss.call_deferred("take_damage", 100000, Vector2.ZERO, "shuriken")
		await process_frame
	_expect(session.run_time > 0.0 and _seen_kills > 0 and _seen_bosses == 1, "battle processes time, kills and boss events")
	_expect(get_nodes_in_group("chests").size() == 1, "boss leaves one chest")
	_expect(is_zero_approx(camera.rotation), "camera shake does not rotate the view")
	_map_check(session._chunk_map)
	for message: String in _failures:
		printerr("SMOKE FAIL: ", message)
	if _failures.is_empty():
		print("SMOKE PASS: %d battle frames" % FRAMES)
	quit(0 if _failures.is_empty() else 1)


func _map_check(map_system: Node) -> void:
	_expect(map_system != null and map_system.get_child_count() > 0, "battle loads map chunks")
	if map_system == null or map_system.get_child_count() == 0:
		return
	var layer := map_system.get_child(0) as TileMapLayer
	_expect(layer != null and layer.tile_set.tile_size == Vector2i(128, 128), "HD atlas is sliced at 128 pixels")
	if layer == null:
		return
	_expect(is_equal_approx(layer.scale.x * layer.tile_set.tile_size.x, 64.0), "tile world grid stays at 64 pixels")
	var cells: Array[Vector2i] = layer.get_used_cells()
	if cells.is_empty():
		return
	var cell: Vector2i = cells[0]
	var world: Vector2 = layer.to_global(layer.map_to_local(cell))
	var chunk: Vector2i = layer.get_meta("chunk_coords")
	_expect(map_system.break_in_radius(world, 1.0) == 1, "world radius breaks a tile")
	var reloaded: TileMapLayer = map_system._make_chunk(chunk)
	_expect(reloaded.get_cell_source_id(cell) == -1, "destroyed tile stays gone when reloaded")
	reloaded.queue_free()


func _replacement(session: Node, player: CharacterBody2D) -> void:
	for entry: Dictionary in player.weapons:
		player.drop_weapon(str(entry["id"]))
	for id: String in ["shuriken", "orbit_blade", "aura", "mine"]:
		player.add_weapon(id)
	var drop: Area2D = load(DROP).instantiate()
	session.add_child(drop)
	drop.global_position = player.global_position + Vector2(100, 0)
	drop.setup("boomerang")
	var inventory: CanvasLayer = session.get_node("InventoryUI")
	inventory.ask_replace("boomerang", drop)
	_expect(paused and inventory.visible, "fifth weapon opens a paused replacement")
	inventory._on_replace_cancel()
	_expect(not paused and not inventory.visible and not drop.is_queued_for_deletion(), "cancel leaves the offered weapon in the world")
	inventory.ask_replace("boomerang", drop)
	inventory._on_replace_pick(1)
	_expect(not paused and player.weapons[1]["id"] == "boomerang" and player.weapons[2]["id"] == "aura", "confirm replaces the exact slot and resumes")


func _expect(condition: bool, description: String) -> void:
	if not condition:
		_failures.append(description)
