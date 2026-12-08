class_name Balance

const DB = preload("res://scripts/autoload/ConfigDB.gd")

## 全部可调数值集中在这里，改平衡只动这一个文件。
## U3 的升级三选一会把这些常量换成可变数值（玩家身上的加成叠加）。

# 玩家
static var PLAYER_SPEED: float = DB.value("balance", "PLAYER_SPEED")
static var PLAYER_MAX_HEALTH: float = DB.value("balance", "PLAYER_MAX_HEALTH")
static var PLAYER_DAMAGE_RATE: float = DB.value("balance", "PLAYER_DAMAGE_RATE")

# 敌人变体（U4）：血量/速度区间/体型/色调/经验/接触伤害倍率
# sprites：两帧走路贴图（assets/mobs/，Kenney CC0）；color 为白色时用贴图原色
# phasing：是否天生穿墙。地面单位一律 false（会被障碍挡住，贴墙滑行绕路），
#          只有会飞的变体给 true。被墙卡住超过约 2.4 秒的怪会短暂穿墙脱困（mob.gd 自愈）。
# ability：该变体的专属能力（见下方 ABILITIES 表）。
#          加一种怪 = MOB_VARIANTS 加一行 + ABILITIES 加一条 + mob.gd 加一个分支。
# hit_radius：碰撞/接触判定圆半径（世界像素）。按"身体"给，不要按包围盒——
# 蝙蝠展翼 54px、野兽 48px，若按包围盒给半径会出现"没碰到却掉血"。
# 变体专属能力表（数值全在这里，mob.gd 只负责按名字执行）
#   split       死亡时分裂成小百足虫（断而不僵；子体不再分裂、不掉任何收益）
#   dive        飞扑：短蓄力后向玩家直线突进一段
#   pounce      扑击：蓄力更久、突进更远的强化版飞扑（魔化野兽）
#   break_walls 撞碎障碍：被墙挡住时直接把瓦片打掉，给后面的怪开路
static var ABILITIES: Dictionary = DB.abilities()

static var MOB_VARIANTS: Dictionary = DB.value("enemies", "MOB_VARIANTS")

# 更次表：t=生效时间（秒），spawn=刷怪间隔，weights=各变体出现权重。
# 节奏偏紧：站桩会在 1~2 波内被围死，走位风筝才有活路。
static var WAVES: Array = DB.value("balance", "WAVES")


# ---------------------------------------------------------------- 难度（P7）
# 影响四件事：怪物血量 / 接触伤害 / 刷怪间隔 / 经验与灵石收益。
# 低难度不惩罚收益、高难度给正反馈——否则没人愿意往上调。
static var DIFFICULTIES: Array = DB.value("balance", "DIFFICULTIES")
static var DEFAULT_DIFFICULTY: String = DB.value("balance", "DEFAULT_DIFFICULTY")


## 当前难度 id（存档里没有或写了个不存在的值 → 退回默认）
static func difficulty_id() -> String:
	var id: String = str(SaveGame.get_setting("difficulty", DEFAULT_DIFFICULTY))
	for d in DIFFICULTIES:
		if str(d["id"]) == id:
			return id
	return DEFAULT_DIFFICULTY


## 难度定义（可传 id 取指定项）
static func difficulty_def(id := "") -> Dictionary:
	var want: String = id if id != "" else difficulty_id()
	for d in DIFFICULTIES:
		if str(d["id"]) == want:
			return d
	return DIFFICULTIES[0]


## 取当前难度的某项倍率：mob_hp / mob_damage / spawn / reward
static func diff(key: String) -> float:
	return float(difficulty_def().get(key, 1.0))


## 取守夜时间对应的当前更次配置
static func current_wave(run_time: float) -> Dictionary:
	var wave: Dictionary = WAVES[0]
	for w in WAVES:
		if run_time >= w["t"]:
			wave = w
	return wave


## 按更次权重随机挑一个变体名
static func pick_variant(wave: Dictionary) -> String:
	var total := 0.0
	for k in wave["weights"]:
		total += wave["weights"][k]
	var r := randf() * total
	for k in wave["weights"]:
		r -= wave["weights"][k]
		if r <= 0.0:
			return k
	return "slime"

# 子弹
static var BULLET_SPEED: float = DB.value("weapons", "BULLET_SPEED")
static var BULLET_RANGE: float = DB.value("weapons", "BULLET_RANGE")

# 法宝（场景里 Timer 的 wait_time 会在 _ready 时被这些值覆盖；刷怪间隔由更次表驱动）
static var GUN_FIRE_INTERVAL: float = DB.value("weapons", "GUN_FIRE_INTERVAL")

# 环绕飞刀（U6）：刀刃绕玩家旋转，碰到敌人造成伤害
static var ORBIT_BLADE_DAMAGE: int = DB.value("weapons", "ORBIT_BLADE_DAMAGE")
static var ORBIT_BLADE_RADIUS: float = DB.value("weapons", "ORBIT_BLADE_RADIUS")
static var ORBIT_BLADE_ROT_SPEED: float = DB.value("weapons", "ORBIT_BLADE_ROT_SPEED")
static var ORBIT_BLADE_HIT_CD: float = DB.value("weapons", "ORBIT_BLADE_HIT_CD")

# 灼热光环（U6）：周期性灼烧玩家周围的敌人
static var AURA_BASE_RADIUS: float = DB.value("weapons", "AURA_BASE_RADIUS")
static var AURA_RADIUS_STEP: float = DB.value("weapons", "AURA_RADIUS_STEP")
static var AURA_BASE_DAMAGE: int = DB.value("weapons", "AURA_BASE_DAMAGE")
static var AURA_DAMAGE_STEP: int = DB.value("weapons", "AURA_DAMAGE_STEP")
static var AURA_INTERVAL: float = DB.value("weapons", "AURA_INTERVAL")

# （已并入品阶）（U6）：手枪额外弹丸围绕瞄准方向的散射间隔
static var BULLET_SPREAD_DEG: float = DB.value("weapons", "BULLET_SPREAD_DEG")

# 链式闪电（P5）：命中敌人后在附近敌人之间跳跃，逐跳衰减。
# 触发源是"任何一次命中"（子弹/飞刀），所以它吃现有法宝的频率，不单独占一个开火节奏。
static var CHAIN_TRIGGER_CD: float = DB.value("weapons", "CHAIN_TRIGGER_CD")
static var CHAIN_RANGE: float = DB.value("weapons", "CHAIN_RANGE")
static var CHAIN_BASE_JUMPS: int = DB.value("weapons", "CHAIN_BASE_JUMPS")
static var CHAIN_JUMP_STEP: int = DB.value("weapons", "CHAIN_JUMP_STEP")
static var CHAIN_BASE_DAMAGE: int = DB.value("weapons", "CHAIN_BASE_DAMAGE")
static var CHAIN_DAMAGE_STEP: int = DB.value("weapons", "CHAIN_DAMAGE_STEP")
static var CHAIN_FALLOFF: float = DB.value("weapons", "CHAIN_FALLOFF")
static var CHAIN_LINE_LIFE: float = DB.value("weapons", "CHAIN_LINE_LIFE")
static var CHAIN_LINE_JITTER: float = DB.value("weapons", "CHAIN_LINE_JITTER")

# 回风梭（P6 第 5 把法宝）：掷出后飞出再折返，去程/返程各能命中一次
static var BOOMERANG_INTERVAL: float = DB.value("weapons", "BOOMERANG_INTERVAL")
static var BOOMERANG_INTERVAL_STEP: float = DB.value("weapons", "BOOMERANG_INTERVAL_STEP")
static var BOOMERANG_INTERVAL_MIN: float = DB.value("weapons", "BOOMERANG_INTERVAL_MIN")
static var BOOMERANG_COUNT_STEP: int = DB.value("weapons", "BOOMERANG_COUNT_STEP")
static var BOOMERANG_SPREAD: float = DB.value("weapons", "BOOMERANG_SPREAD")
static var BOOMERANG_SPEED: float = DB.value("weapons", "BOOMERANG_SPEED")
static var BOOMERANG_RETURN_SPEED: float = DB.value("weapons", "BOOMERANG_RETURN_SPEED")
static var BOOMERANG_RANGE: float = DB.value("weapons", "BOOMERANG_RANGE")
static var BOOMERANG_RETURN_CATCH: float = DB.value("weapons", "BOOMERANG_RETURN_CATCH")
static var BOOMERANG_HIT_RADIUS: float = DB.value("weapons", "BOOMERANG_HIT_RADIUS")
static var BOOMERANG_DAMAGE: int = DB.value("weapons", "BOOMERANG_DAMAGE")
static var BOOMERANG_DAMAGE_STEP: int = DB.value("weapons", "BOOMERANG_DAMAGE_STEP")
static var BOOMERANG_KNOCKBACK: float = DB.value("weapons", "BOOMERANG_KNOCKBACK")

# 地火符阵（P6 第 6 把法宝）：身周布符，妖近即爆
static var MINE_INTERVAL: float = DB.value("weapons", "MINE_INTERVAL")
static var MINE_INTERVAL_STEP: float = DB.value("weapons", "MINE_INTERVAL_STEP")
static var MINE_INTERVAL_MIN: float = DB.value("weapons", "MINE_INTERVAL_MIN")
static var MINE_MAX: int = DB.value("weapons", "MINE_MAX")
static var MINE_ARM_TIME: float = DB.value("weapons", "MINE_ARM_TIME")
static var MINE_LIFE: float = DB.value("weapons", "MINE_LIFE")
static var MINE_MAX_DISTANCE: float = DB.value("weapons", "MINE_MAX_DISTANCE")
static var MINE_TRIGGER_RADIUS: float = DB.value("weapons", "MINE_TRIGGER_RADIUS")
static var MINE_BLAST_RADIUS: float = DB.value("weapons", "MINE_BLAST_RADIUS")
static var MINE_DAMAGE: int = DB.value("weapons", "MINE_DAMAGE")
static var MINE_DAMAGE_STEP: int = DB.value("weapons", "MINE_DAMAGE_STEP")
static var MINE_KNOCKBACK: float = DB.value("weapons", "MINE_KNOCKBACK")
static var MINE_SPAWN_OFFSET: float = DB.value("weapons", "MINE_SPAWN_OFFSET")

# 法宝进化（P3→P6）：**法宝升到 weapons.gd 的 max_level 时自动进入进化形态**。
# （旧版"第 6 张同名卡触发进化"已随法宝卡移出卡池而取消）
# 环形刀刃 → 刃风暴
static var BLADE_EVOLVE_ROT_MULT: float = DB.value("weapons", "BLADE_EVOLVE_ROT_MULT")
static var BLADE_EVOLVE_RADIUS_BONUS: float = DB.value("weapons", "BLADE_EVOLVE_RADIUS_BONUS")
static var BLADE_EVOLVE_DAMAGE_BONUS: int = DB.value("weapons", "BLADE_EVOLVE_DAMAGE_BONUS")
# 灼热光环 → 烈日领域
static var AURA_EVOLVE_INTERVAL: float = DB.value("weapons", "AURA_EVOLVE_INTERVAL")
static var AURA_EVOLVE_DAMAGE_BONUS: int = DB.value("weapons", "AURA_EVOLVE_DAMAGE_BONUS")
# （已并入品阶） → 剑光化灵
static var GUN_EVOLVE_EXTRA_BULLETS: int = DB.value("weapons", "GUN_EVOLVE_EXTRA_BULLETS")
static var GUN_EVOLVE_FIRE_RATE_MULT: float = DB.value("weapons", "GUN_EVOLVE_FIRE_RATE_MULT")
# 链式闪电 → 雷神之怒
static var CHAIN_EVOLVE_EXTRA_JUMPS: int = DB.value("weapons", "CHAIN_EVOLVE_EXTRA_JUMPS")
static var CHAIN_EVOLVE_FALLOFF: float = DB.value("weapons", "CHAIN_EVOLVE_FALLOFF")
# 回风梭 → 风卷残云
static var BOOMERANG_EVOLVE_SPEED_MULT: float = DB.value("weapons", "BOOMERANG_EVOLVE_SPEED_MULT")
static var BOOMERANG_EVOLVE_RANGE_BONUS: float = DB.value("weapons", "BOOMERANG_EVOLVE_RANGE_BONUS")
static var BOOMERANG_EVOLVE_DAMAGE: int = DB.value("weapons", "BOOMERANG_EVOLVE_DAMAGE")
# 地火符阵 → 天罗地网
static var MINE_EVOLVE_RADIUS_BONUS: float = DB.value("weapons", "MINE_EVOLVE_RADIUS_BONUS")
static var MINE_EVOLVE_DAMAGE: int = DB.value("weapons", "MINE_EVOLVE_DAMAGE")

# 主动技能数值（P6）
static var SKILL_SHURIKEN_COUNT: int = DB.value("skills", "SKILL_SHURIKEN_COUNT")
static var SKILL_SHURIKEN_DAMAGE_BONUS: int = DB.value("skills", "SKILL_SHURIKEN_DAMAGE_BONUS")
static var SKILL_BLADE_RADIUS: float = DB.value("skills", "SKILL_BLADE_RADIUS")
static var SKILL_BLADE_DAMAGE: int = DB.value("skills", "SKILL_BLADE_DAMAGE")
static var SKILL_AURA_RADIUS: float = DB.value("skills", "SKILL_AURA_RADIUS")
static var SKILL_AURA_DAMAGE: int = DB.value("skills", "SKILL_AURA_DAMAGE")
# ---------- 第二神通与融合神通（P7）----------
# 御剑疾影（本命飞剑）：短时间疾奔，途中撞伤贴身的妖（位移手段，割草游戏里最值钱）
static var SKILL_DASH_TIME: float = DB.value("skills", "SKILL_DASH_TIME")
static var SKILL_DASH_SPEED_MULT: float = DB.value("skills", "SKILL_DASH_SPEED_MULT")
static var SKILL_DASH_DAMAGE: int = DB.value("skills", "SKILL_DASH_DAMAGE")
static var SKILL_DASH_HIT_RADIUS: float = DB.value("skills", "SKILL_DASH_HIT_RADIUS")
# 剑环外放（周天剑环）：护身剑一次性向外飞出
static var SKILL_RING_DAMAGE: int = DB.value("skills", "SKILL_RING_DAMAGE")
static var SKILL_RING_SPEED: float = DB.value("skills", "SKILL_RING_SPEED")
static var SKILL_RING_RANGE: float = DB.value("skills", "SKILL_RING_RANGE")
# 焚地火域（离火法环）：脚下留一片持续燃烧的火海
static var SKILL_FIRE_RADIUS: float = DB.value("skills", "SKILL_FIRE_RADIUS")
static var SKILL_FIRE_TIME: float = DB.value("skills", "SKILL_FIRE_TIME")
static var SKILL_FIRE_TICK: float = DB.value("skills", "SKILL_FIRE_TICK")
static var SKILL_FIRE_DAMAGE: int = DB.value("skills", "SKILL_FIRE_DAMAGE")
# 蓄雷引弧（连环雷符）：一段时间内电弧跳得更多、触发更快
static var SKILL_CHARGE_TIME: float = DB.value("skills", "SKILL_CHARGE_TIME")
static var SKILL_CHARGE_EXTRA_JUMPS: int = DB.value("skills", "SKILL_CHARGE_EXTRA_JUMPS")
static var SKILL_CHARGE_CD_MULT: float = DB.value("skills", "SKILL_CHARGE_CD_MULT")
# 穿云巨梭（回风梭）：一枚巨型飞梭走直线穿透全部敌人，不折返
static var SKILL_PIERCE_DAMAGE: int = DB.value("skills", "SKILL_PIERCE_DAMAGE")
static var SKILL_PIERCE_SPEED: float = DB.value("skills", "SKILL_PIERCE_SPEED")
static var SKILL_PIERCE_RANGE: float = DB.value("skills", "SKILL_PIERCE_RANGE")
static var SKILL_PIERCE_RADIUS: float = DB.value("skills", "SKILL_PIERCE_RADIUS")
# 符阵合围（地火符阵）：立刻引爆场上所有符雷（逐张错开 0.08 秒，看着是连锁）
static var SKILL_DETONATE_STAGGER: float = DB.value("skills", "SKILL_DETONATE_STAGGER")
# 融合：焚天剑轮（剑环外放 + 火域）/ 惊雷剑引（剑雨 + 天雷）
static var SKILL_FUSION_INFERNO_DAMAGE: int = DB.value("skills", "SKILL_FUSION_INFERNO_DAMAGE")
static var SKILL_FUSION_STORM_BOLTS: int = DB.value("skills", "SKILL_FUSION_STORM_BOLTS")

static var SKILL_WHIRLWIND_COUNT: int = DB.value("skills", "SKILL_WHIRLWIND_COUNT")
static var SKILL_THUNDERNET_COUNT: int = DB.value("skills", "SKILL_THUNDERNET_COUNT")
static var SKILL_THUNDERNET_RADIUS: float = DB.value("skills", "SKILL_THUNDERNET_RADIUS")
static var SKILL_THUNDERNET_FUSE: float = DB.value("skills", "SKILL_THUNDERNET_FUSE")

# 法宝掉落（P6）：普通怪小概率掉；妖王必掉（见 mob.gd）
static var WEAPON_DROP_CHANCE: float = DB.value("balance", "WEAPON_DROP_CHANCE")
# 材料掉落概率（P6 法宝升级用）
static var MATERIAL_DROP_CHANCE: float = DB.value("balance", "MATERIAL_DROP_CHANCE")
static var CRYSTAL_DROP_CHANCE: float = DB.value("balance", "CRYSTAL_DROP_CHANCE")
static var SKILL_BOOK_DROP_CHANCE: float = DB.value("balance", "SKILL_BOOK_DROP_CHANCE")

# 法宝获取（P6 调整）：原来 4% 太稀，开局两分钟一把都掉不出来（实测站桩 3 分钟 66 斩妖 = 0 把）。
# 现在提高基础概率 + 开局保底，并且限制地上同时存在的把数，避免满地掉落物堆积。
static var WEAPON_PITY_TIME: float = DB.value("balance", "WEAPON_PITY_TIME")
static var WEAPON_PITY_KILLS: int = DB.value("balance", "WEAPON_PITY_KILLS")
static var WEAPON_PITY_MAX: int = DB.value("balance", "WEAPON_PITY_MAX")
                                 # 把 3 把保底全发完，中期就没 loot 期待感了（实测机器人 20 斩妖就该有 2~3 把）
static var WEAPON_PITY_FIRST_TIME: float = DB.value("balance", "WEAPON_PITY_FIRST_TIME")
static var WEAPON_DROP_NEAR_TIME: float = DB.value("balance", "WEAPON_DROP_NEAR_TIME")
static var WEAPON_DROP_NEAR_RADIUS: float = DB.value("balance", "WEAPON_DROP_NEAR_RADIUS")
static var WEAPON_DROP_MAX_GROUND: int = DB.value("balance", "WEAPON_DROP_MAX_GROUND")
# 起手等级（P8 武器随角色）：
#   BASE_WEAPON_LEVEL  本命飞剑默认起手等级（守山人 4、其余 3，逐角色可覆盖）
#   SIGNATURE_LEVEL    签名法宝起手等级——1 级的剑环只有 1 把剑、法环几乎贴脸，手感像没给
static var START_WEAPON_LEVEL: int = DB.value("balance", "START_WEAPON_LEVEL")
static var BASE_WEAPON_LEVEL: int = DB.value("balance", "BASE_WEAPON_LEVEL")
static var SIGNATURE_LEVEL: int = DB.value("balance", "SIGNATURE_LEVEL")

# 法宝被动（P6 模型 B）：法宝 = 被动效果 + 提供技能，**被动等级 = 法宝等级**。
# 本命飞剑（被动=自动投掷）：每 WEAPON_SHURIKEN_LEVEL_STEP 级多 1 发弹丸、+1 伤害；射速线性提升
static var WEAPON_SHURIKEN_LEVEL_STEP: int = DB.value("weapons", "WEAPON_SHURIKEN_LEVEL_STEP")
static var WEAPON_SHURIKEN_RATE_PER_LEVEL: float = DB.value("weapons", "WEAPON_SHURIKEN_RATE_PER_LEVEL")
# 环形刀刃 / 灼热光环 / 链式闪电的被动等级直接传给各自节点，曲线见各自 *_STEP 常量

# 技能「雷神之怒」（P6）：同时向多个目标劈下闪电，每道都额外跳跃、伤害提升
static var SKILL_THUNDER_ORIGINS: int = DB.value("skills", "SKILL_THUNDER_ORIGINS")
static var SKILL_THUNDER_EXTRA_JUMPS: int = DB.value("skills", "SKILL_THUNDER_EXTRA_JUMPS")
static var SKILL_THUNDER_DAMAGE_BONUS: int = DB.value("skills", "SKILL_THUNDER_DAMAGE_BONUS")
static var SKY_BOLT_HEIGHT: float = DB.value("balance", "SKY_BOLT_HEIGHT")

# 灵力（蓝条，P6 技能系统）：技能消耗蓝，随时间回复。
static var MANA_MAX: float = DB.value("balance", "MANA_MAX")
static var MANA_START: float = DB.value("balance", "MANA_START")
static var MANA_REGEN: float = DB.value("balance", "MANA_REGEN")

# 摄像机抖动（Juice.shake 的 4/5 号参数）：**只保留位移，关掉旋转**。
# 为什么关旋转：Juice 默认 max_roll=0.08 弧度（4.6°），而我们的 shake 由"打中/被撞"高频触发，
# 实测战斗中摄像机在 -3.4°~+1.1° 之间每 0.12 秒随机跳变——画面绕中心转，玩家看到的是"人物在转"
# （侧面走路时最明显）。位移抖动保留，打击感不受影响。
static var CAMERA_SHAKE_OFFSET : Vector2 = DB.vector2()

static var CAMERA_SHAKE_DECAY: float = DB.value("balance", "CAMERA_SHAKE_DECAY")

# 抖动总闸（2026-09-24 调手感）：抖动是 trauma 制（累加、实际抖动 = trauma²），
# 而**每斩一只怪都 +0.35**——实测两分钟战斗里 51%~84% 的帧画面偏移 >4px，也就是"一直在抖"。
# 对策三件：整体强度 GAIN、连杀时小抖自动变弱（热度）、大抖（妖王）不受影响。
# 想整体更抖/更稳：只改 CAMERA_SHAKE_GAIN。
static var CAMERA_SHAKE_GAIN: float = DB.value("balance", "CAMERA_SHAKE_GAIN")
static var CAMERA_SHAKE_BIG: float = DB.value("balance", "CAMERA_SHAKE_BIG")
static var CAMERA_SHAKE_HEAT_STEP: float = DB.value("balance", "CAMERA_SHAKE_HEAT_STEP")
static var CAMERA_SHAKE_HEAT_DECAY: float = DB.value("balance", "CAMERA_SHAKE_HEAT_DECAY")
static var CAMERA_SHAKE_SWARM_FLOOR: float = DB.value("balance", "CAMERA_SHAKE_SWARM_FLOOR")

# 定帧 hitstop（2026-09-24）：原来**每斩一只怪**都冻结 0.05s，
# 实测战斗中有 6%~22% 的帧 time_scale 被钉在 0（连杀时等于一直卡着）。
# 现在普通斩妖有最小间隔，且时长缩短；priority（妖王）不受限。
static var HITSTOP_MIN_INTERVAL: float = DB.value("balance", "HITSTOP_MIN_INTERVAL")
static var HITSTOP_MOB_DEATH: float = DB.value("balance", "HITSTOP_MOB_DEATH")

# 胜利条件（P5）：活满 SURVIVE_WIN_TIME 秒，或斩妖 VICTORY_BOSS_KILLS 只妖王，任一达成即胜利。
static var SURVIVE_WIN_TIME: float = DB.value("balance", "SURVIVE_WIN_TIME")
# 妖王 120/300/480/660/840 秒刷出——5 只的胜利线（~840s+）与 15 分钟线**收拢**。
# 旧值 3 会让游戏在 480 秒就结算，900 秒那条线永远到不了（机器人实测 3 局全在 8 分钟附近结束）。
static var VICTORY_BOSS_KILLS: int = DB.value("balance", "VICTORY_BOSS_KILLS")

# 妖王（P4）：每 BOSS_INTERVAL 秒来袭一只，血量按来过几只递增。
# 三段循环 AI：追击 3s → 蓄力 0.7s（闪白预示）→ 冲锋 0.8s（3.2 倍速直线）。
static var BOSS_INTERVAL: float = DB.value("enemies", "BOSS_INTERVAL")
static var BOSS_FIRST_DELAY: float = DB.value("enemies", "BOSS_FIRST_DELAY")
static var BOSS_BASE_HP: int = DB.value("enemies", "BOSS_BASE_HP")
static var BOSS_HP_PER_KILL: int = DB.value("enemies", "BOSS_HP_PER_KILL")
static var BOSS_SPEED: float = DB.value("enemies", "BOSS_SPEED")
static var BOSS_CHARGE_SPEED_MULT: float = DB.value("enemies", "BOSS_CHARGE_SPEED_MULT")
static var BOSS_CHARGE_PHASE: Dictionary = DB.value("enemies", "BOSS_CHARGE_PHASE")


static var BOSS_XP: int = DB.value("enemies", "BOSS_XP")
static var BOSS_CONTACT: float = DB.value("enemies", "BOSS_CONTACT")
static var BOSS_KNOCKBACK_RESIST: float = DB.value("enemies", "BOSS_KNOCKBACK_RESIST")
static var BOSS_HIT_RADIUS: float = DB.value("enemies", "BOSS_HIT_RADIUS")
# 妖王冲锋时会把沿途的瓦片障碍撞碎（自己穿墙，但顺手给玩家和杂兵开路）
static var BOSS_BREAK_RADIUS: float = DB.value("enemies", "BOSS_BREAK_RADIUS")
static var BOSS_BREAK_CD: float = DB.value("enemies", "BOSS_BREAK_CD")
# 妖王专属贴图（AI 生成后放入 assets/mobs/；缺失时回退用坦克贴图染色）


# 宝箱（P4）：妖王必掉，走过去开启，随机奖励。
# 权重：材料礼包 → 直接升级 → 其余灵石
static var CHEST_COIN_MIN: int = DB.value("balance", "CHEST_COIN_MIN")
static var CHEST_COIN_MAX: int = DB.value("balance", "CHEST_COIN_MAX")
static var CHEST_MATERIAL_CHANCE: float = DB.value("balance", "CHEST_MATERIAL_CHANCE")
static var CHEST_FREE_UPGRADE_CHANCE: float = DB.value("balance", "CHEST_FREE_UPGRADE_CHANCE")
static var CHEST_SCRAP_AMOUNT: int = DB.value("balance", "CHEST_SCRAP_AMOUNT")
static var CHEST_CRYSTAL_AMOUNT: int = DB.value("balance", "CHEST_CRYSTAL_AMOUNT")

# 击退（P1 打磨）：命中把敌人推开，数值为初速度（px/s），摩擦衰减见 mob.gd
static var KNOCKBACK_BULLET: float = DB.value("balance", "KNOCKBACK_BULLET")
static var KNOCKBACK_BLADE: float = DB.value("balance", "KNOCKBACK_BLADE")
static var KNOCKBACK_MAX: float = DB.value("balance", "KNOCKBACK_MAX")
static var KNOCKBACK_FRICTION: float = DB.value("balance", "KNOCKBACK_FRICTION")

# 经验与成长（U3）
static var GEM_VALUE: int = DB.value("balance", "GEM_VALUE")
static var PICKUP_RADIUS: float = DB.value("balance", "PICKUP_RADIUS")
static var GEM_DRIFT_SPEED: float = DB.value("balance", "GEM_DRIFT_SPEED")
static var LEVEL_UP_HEAL: float = DB.value("balance", "LEVEL_UP_HEAL")

# 灵石掉落（P2 局外经济）：每变体的掉落概率与数量
static var COIN_DROPS: Dictionary = DB.value("balance", "COIN_DROPS")
static var COIN_VALUE: int = DB.value("balance", "COIN_VALUE")

# 商店（P2 局外永久强化）：花费 = cost ×（当前等级+1），效果在 player._ready 应用
static var SHOP: Array = DB.value("upgrades", "SHOP")
static var SHOP_HP_PER_LEVEL: float = DB.value("upgrades", "SHOP_HP_PER_LEVEL")
static var SHOP_DMG_PER_LEVEL: int = DB.value("upgrades", "SHOP_DMG_PER_LEVEL")
static var SHOP_SPD_PER_LEVEL: float = DB.value("upgrades", "SHOP_SPD_PER_LEVEL")
static var SHOP_MAG_PER_LEVEL: float = DB.value("upgrades", "SHOP_MAG_PER_LEVEL")


## 升到 level 级需要攒的经验：前期轻松（5/7/9……），
## 中期稳步上涨，11 级后封顶稳定在 25。
static func xp_for_level(level: int) -> int:
	# 前期快（头几级一两颗灵珠就升），中后期超线性增长。
	# ⚠️ 旧版是 min(3+2L, 25)：25 封顶意味着后期每 25 点经验就升一级，
	# 机器人实测 8 分钟升到 300 级（≈每秒弹一次三选一，属性也跟着爆炸）。
	# 新曲线下 480 秒约 55 级、900 秒约 75 级（MS_BOT 实测）。
	return int(3.0 + level * 2.0 + pow(float(level), 1.7) * 0.12)
