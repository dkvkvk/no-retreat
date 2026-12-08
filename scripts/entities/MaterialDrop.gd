extends DropActor

## 材料 / 神通残卷掉落物（P6）：复用灵石的磁吸拾取手感。
## kind = "material"（带 material_id）或 "book"（神通残卷）。
## 图标缺失时用代码画的菱形占位（材料=蓝绿，书=金）。

var kind := "material"
var material_id := "scrap"
var _t := 0.0
var _sprite: Sprite2D



func _ready():
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	add_child(shape)

	var icon := _icon_path()
	_sprite = Sprite2D.new()
	if icon != "" and AssetRegistry.has(icon):
		_sprite.texture = AssetRegistry.get_texture(icon)
		_sprite.scale = AssetRegistry.compute_world_scale(icon)
		VFX.drop_halo(_sprite)
	else:
		_sprite.texture = null
	add_child(_sprite)

	if _sprite.texture == null:
		# 占位：材料=蓝绿菱形，书=金色菱形
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([
			Vector2(0, -13), Vector2(11, 0), Vector2(0, 13), Vector2(-11, 0),
		])
		poly.color = Color(0.5, 1.0, 0.85) if kind == "material" else Color(1.0, 0.85, 0.35)
		add_child(poly)

	VFX.drop_spawn_for(self, VFX.C_GOLD if kind == "book" else VFX.C_GREEN)
	Juice.pop(self, 1.3)
	body_entered.connect(_on_body_entered)


func _icon_path() -> String:
	if kind == "book":
		return "drop.skill_book"
	var m: Dictionary = Weapons.MATERIALS.get(material_id, {})
	return m.get("icon", "")


func setup(p_kind: String, p_material := "scrap") -> void:
	kind = p_kind
	material_id = p_material


func _process(delta: float) -> void:
	_t += delta
	# 呼吸，掉在地上更醒目
	if _sprite.texture != null:
		_sprite.scale = AssetRegistry.compute_world_scale(_icon_path()) * (1.0 + 0.10 * sin(_t * 4.0))
	else:
		scale = Vector2.ONE * (1.0 + 0.10 * sin(_t * 4.0))


func _physics_process(delta: float) -> void:
	if player == null:
		return
	move_toward_player(delta)


func _on_body_entered(body: Node) -> void:
	collect_if_player(body, _collect)


func _collect() -> void:
	VFX.pickup_pop(global_position, VFX.C_GOLD if kind == "book" else VFX.C_GREEN)
	if kind == "book":
		player.add_skill_book()
		Audio.play("sfx.pickup", false, 1.7, 0.35)
	else:
		player.add_material(material_id, 1)
		Audio.play("sfx.pickup", false, randf_range(1.2, 1.5), 0.25)
