extends SceneTree

var _failures: Array[String]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var registry: Node = root.get_node("AssetRegistry")
	var ids: Array = registry.ids()
	_expect(ids.size() == 75, "expected all 75 asset IDs")
	var loaded := 0
	for id: String in ids:
		var before: int = _failures.size()
		var entry: Dictionary = registry.metadata(id)
		match str(entry.get("category", "")):
			"bgm", "sfx":
				var stream: AudioStream = registry.get_audio(id)
				_expect(stream != null and stream.get_length() > 0.0, id + " must load as playable audio")
			_:
				_check_texture(registry, id, entry)
		if before == _failures.size():
			loaded += 1
	for failure: String in _failures:
		printerr("ASSET FAIL: ", failure)
	if _failures.is_empty():
		print("ASSET PASS: %d/%d assets" % [loaded, ids.size()])
	quit(0 if _failures.is_empty() else 1)


func _check_texture(registry: Node, id: String, entry: Dictionary) -> void:
	var texture: Texture2D = registry.get_texture(id)
	_expect(texture != null, id + " must load as Texture2D")
	if texture == null:
		return
	var dimensions: Array = entry["size"]
	var cell: Vector2 = registry.cell_size(id)
	var scale: Vector2 = registry.compute_world_scale(id)
	_expect(texture.get_size() == Vector2(dimensions[0], dimensions[1]), id + " pixels match the manifest")
	_expect(cell.x > 0.0 and cell.y > 0.0 and scale.is_finite() and scale.x > 0.0 and scale.y > 0.0, id + " has valid dimensions and scale")
	var world: Array = entry.get("world_size", [])
	if world.size() == 2:
		_expect((cell * scale).is_equal_approx(Vector2(world[0], world[1])), id + " matches world size")
	if entry.has("world_height"):
		_expect(is_equal_approx(cell.y * scale.y, float(entry["world_height"])), id + " matches world height")
	if entry.has("foot_y"):
		var foot: float = registry.get_foot_offset_y(id)
		_expect(is_equal_approx(foot + (float(entry["foot_y"]) - cell.y * 0.5) * scale.y, 0.0), id + " feet land at the origin")
	var grid: Dictionary = entry.get("grid", {})
	if not grid.is_empty():
		_expect(cell * Vector2(grid["cols"], grid["rows"]) == texture.get_size(), id + " atlas regions lie inside the image")
	if id.begins_with("hero.") and not grid.is_empty():
		var frames: SpriteFrames = registry.build_hero_frames(id)
		for direction: String in ["down", "up", "left", "right"]:
			_expect(frames.get_frame_count("idle_" + direction) == 1 and frames.get_frame_count("walk_" + direction) == 4, id + " has an idle and four walk frames for " + direction)
		var right: AtlasTexture = frames.get_frame_texture("walk_right", 0)
		_expect(right.region.position.x == cell.x * 3.0, id + " uses the original fourth right-facing column")
	if id.begins_with("mob."):
		var frames: SpriteFrames = registry.build_mob_frames(id)
		_expect(frames.get_frame_count("walk") == 4, id + " has four walk frames")


func _expect(condition: bool, description: String) -> void:
	if not condition:
		_failures.append(description)
