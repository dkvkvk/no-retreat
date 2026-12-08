extends DropActor

## 经验宝石：怪死后掉落。进入玩家拾取半径会被加速吸过来，碰到玩家即收取。
## 外观用 icon_gem.png，外面套一层柔光 + 呼吸缩放——深色石板地面上原本太小太暗，
## 玩家反馈"掉落的经验不显眼"，所以这里放大并加了发光。

const PULSE_SPEED := 4.0       # 呼吸速度
const PULSE_DEPTH := 0.12      # 呼吸幅度

var value := Balance.GEM_VALUE
var _visual: Sprite2D
var _glow: Sprite2D
var _t := 0.0



func _ready():
	Juice.pop(self, 1.4)
	_visual = $Visual
	_visual.texture = AssetRegistry.get_texture("drop.xp_gem")
	_visual.scale = AssetRegistry.compute_world_scale("drop.xp_gem")
	# 柔光层：同贴图放大、低透明度、青色偏亮，垫在本体后面
	_glow = Sprite2D.new()
	_glow.texture = _visual.texture
	_glow.scale = _visual.scale * 1.55
	_glow.modulate = Color(0.45, 1.0, 1.0, 0.35)
	_glow.show_behind_parent = true
	add_child(_glow)
	VFX.drop_halo(_visual)
	VFX.drop_spawn_for(self, VFX.C_CYAN)


func _process(delta):
	_t += delta
	# 呼吸：本体轻微缩放 + 柔光忽明忽暗，在杂乱地面上更容易被注意到
	var k: float = 1.0 + PULSE_DEPTH * sin(_t * PULSE_SPEED)
	_visual.scale = AssetRegistry.compute_world_scale("drop.xp_gem") * k
	_glow.modulate.a = 0.22 + 0.20 * (0.5 + 0.5 * sin(_t * PULSE_SPEED))


func _physics_process(delta):
	move_toward_player(delta)


func _on_body_entered(body: Node) -> void:
	collect_if_player(body, _collect)


func _collect() -> void:
	VFX.pickup_pop(global_position, VFX.C_CYAN)
	Audio.play("sfx.pickup", false, randf_range(1.1, 1.35), 0.2)
	player.add_xp(value)
