extends Node

const MANIFEST := "res://assets/manifest.json"
const REQUIRED := [
	"hero.shou_shan", "hero.fu_xiu", "hero.jian_xiu", "hero.dan_xiu", "hero.shadow",
	"portrait.shou_shan", "portrait.fu_xiu", "portrait.jian_xiu", "portrait.dan_xiu",
	"mob.slime", "mob.runner", "mob.tank", "mob.elite", "mob.boss",
	"ground.mountain_stone", "tile.tileset",
	"proj.flying_sword", "proj.orbit_blade", "proj.boomerang", "proj.mine", "proj.aura_ring", "proj.talisman_particle",
	"drop.xp_gem", "drop.coin", "drop.chest", "drop.weapon", "drop.scrap", "drop.crystal", "drop.skill_book",
	"weapon.shuriken", "weapon.orbit_blade", "weapon.aura", "weapon.boomerang", "weapon.mine", "weapon.chain_lightning",
	"skill.shuriken_burst", "skill.dash_blade", "skill.blade_storm", "skill.ring_release",
	"skill.sunburst", "skill.fire_field", "skill.thunder", "skill.charge_storm", "skill.whirlwind_volley",
	"skill.pierce_shuttle", "skill.thunder_net", "skill.detonate_all", "skill.inferno_ring", "skill.storm_volley",
	"card.speed", "card.fire_rate", "card.damage", "card.max_health", "card.magnet",
	"fx.glow", "fx.star", "fx.spark", "fx.smoke", "fx.ink_splash", "fx.slash_arc",
	"app.icon", "bg.menu", "bg.gameover", "bg.victory", "bg.cover",
	"bgm.menu", "bgm.battle", "sfx.shoot", "sfx.hit", "sfx.enemy_die",
	"sfx.hurt", "sfx.pickup", "sfx.level_up", "sfx.skill_cast", "sfx.game_over",
]

var _assets: Dictionary
var _resources: Dictionary
var _frames: Dictionary


func _ready() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme != null and theme.default_font != null:
		var serif: FontFile = load("res://fonts/BuTuiSerifSC.ttf")
		if serif != null:
			serif.fallbacks = [theme.default_font]
			theme.default_font = serif
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not parsed is Dictionary or parsed.get("schema_version") != 1 or not parsed.get("assets") is Dictionary:
		push_error("AssetRegistry: invalid or missing " + MANIFEST)
		return
	_assets = parsed["assets"]
	for id: String in REQUIRED:
		if not _assets.has(id):
			push_error("AssetRegistry: missing required asset_id " + id)
	for id: String in _assets:
		if id == "bg.cover" and not OS.has_feature("editor"):
			continue # Source cover is explicitly excluded from exports.
		var entry: Dictionary = metadata(id)
		if not _valid_entry(entry) or not ResourceLoader.exists(_resource_path(entry)):
			push_error("AssetRegistry: invalid or missing resource for " + id + ": " + str(entry.get("path", "")))


func _valid_entry(entry: Dictionary) -> bool:
	if entry.is_empty():
		return false
	var category: String = str(entry.get("category", ""))
	var path: String = _resource_path(entry)
	if category in ["bgm", "sfx"]:
		return path.get_extension() == "wav"
	var size: Variant = entry.get("size")
	if path.get_extension() != "png" or not size is Array or size.size() != 2:
		return false
	var dimensions: Vector2 = _pair(size)
	if dimensions.x <= 0 or dimensions.y <= 0:
		return false
	var grid: Variant = entry.get("grid", {})
	if not grid is Dictionary:
		return false
	if not grid.is_empty():
		var cell: Variant = grid.get("cell")
		if not cell is Array or cell.size() != 2:
			return false
		var pixels: Vector2 = _pair(cell)
		if pixels.x <= 0 or pixels.y <= 0:
			return false
		if pixels * Vector2(grid.get("cols", 0), grid.get("rows", 0)) != dimensions:
			return false
		if entry.has("foot_y") and not (float(entry["foot_y"]) > 0.0 and float(entry["foot_y"]) <= pixels.y):
			return false
	if entry.has("world_size"):
		var world: Variant = entry["world_size"]
		if not world is Array or world.size() != 2 or float(world[0]) <= 0.0 or float(world[1]) <= 0.0:
			return false
	if entry.has("world_height") and float(entry["world_height"]) <= 0.0:
		return false
	return true


func ids() -> Array:
	return _assets.keys()


func has(asset_id: String) -> bool:
	return _assets.has(asset_id)


func metadata(asset_id: String) -> Dictionary:
	var entry: Variant = _assets.get(asset_id)
	return entry.duplicate(true) if entry is Dictionary else {}


func _resource_path(entry: Dictionary) -> String:
	var path: String = str(entry.get("path", ""))
	if path.is_empty() or path.is_absolute_path() or ".." in path.split("/") or "\\" in path:
		return ""
	return "res://assets/" + path


func _get_resource(asset_id: String) -> Resource:
	if _resources.has(asset_id):
		return _resources[asset_id]
	var path: String = _resource_path(metadata(asset_id))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("AssetRegistry: cannot load asset_id " + asset_id)
		return null
	var resource: Resource = load(path)
	if resource != null:
		_resources[asset_id] = resource
	return resource


func get_texture(asset_id: String) -> Texture2D:
	return _get_resource(asset_id) as Texture2D


func get_audio(asset_id: String) -> AudioStream:
	return _get_resource(asset_id) as AudioStream


func _pair(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1])) if value.size() == 2 else Vector2.ZERO


func cell_size(asset_id: String) -> Vector2:
	var entry: Dictionary = metadata(asset_id)
	var grid: Dictionary = entry.get("grid", {})
	var size: Array = grid.get("cell", entry.get("size", []))
	return _pair(size)


func compute_world_scale(asset_id: String) -> Vector2:
	var pixels: Vector2 = cell_size(asset_id)
	if pixels.x <= 0.0 or pixels.y <= 0.0:
		return Vector2.ONE
	var entry: Dictionary = metadata(asset_id)
	var world_size: Vector2 = _pair(entry.get("world_size", []))
	if world_size.x > 0.0 and world_size.y > 0.0:
		return world_size / pixels
	return Vector2.ONE * float(entry.get("world_height", pixels.y)) / pixels.y


## Signed position relative to the actor origin for a centered sprite.
func get_foot_offset_y(asset_id: String) -> float:
	var height: float = cell_size(asset_id).y
	var foot: float = float(metadata(asset_id).get("foot_y", height))
	return (height * 0.5 - foot) * compute_world_scale(asset_id).y


func make_sprite(asset_id: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = get_texture(asset_id)
	sprite.scale = compute_world_scale(asset_id)
	return sprite


func build_hero_frames(asset_id: String, fps := 9.0) -> SpriteFrames:
	var key: String = "%s:hero:%s" % [asset_id, fps]
	if _frames.has(key):
		return _frames[key]
	var grid: Dictionary = metadata(asset_id).get("grid", {})
	var directions: Dictionary = grid.get("dir_cols", {})
	var sheet: Texture2D = get_texture(asset_id)
	var cell: Vector2 = cell_size(asset_id)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for dir: String in ["down", "up", "left", "right"]:
		var column: int = int(directions.get(dir, directions.get("left", 0)))
		_add_animation(frames, "idle_" + dir, 1.0, false)
		_add_animation(frames, "walk_" + dir, fps, true)
		frames.add_frame("idle_" + dir, _frame(sheet, cell, column, 0))
		for row in int(grid.get("rows", 0)):
			frames.add_frame("walk_" + dir, _frame(sheet, cell, column, row))
	_frames[key] = frames
	return frames


func build_mob_frames(asset_id: String, fps := 8.0) -> SpriteFrames:
	var key: String = "%s:mob:%s" % [asset_id, fps]
	if _frames.has(key):
		return _frames[key]
	var grid: Dictionary = metadata(asset_id).get("grid", {})
	var sheet: Texture2D = get_texture(asset_id)
	var cell: Vector2 = cell_size(asset_id)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "walk", fps, true)
	for column in int(grid.get("cols", 0)):
		frames.add_frame("walk", _frame(sheet, cell, column, 0))
	_frames[key] = frames
	return frames


func _add_animation(frames: SpriteFrames, id: String, fps: float, loop: bool) -> void:
	frames.add_animation(id)
	frames.set_animation_speed(id, fps)
	frames.set_animation_loop(id, loop)


func _frame(sheet: Texture2D, cell: Vector2, column: int, row: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = Rect2(Vector2(column, row) * cell, cell)
	texture.filter_clip = true
	return texture
