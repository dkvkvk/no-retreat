class_name Weapons

const DB = preload("res://scripts/autoload/ConfigDB.gd")

## 法宝数据表（P6）。
##
## **模型 B（2026-09-21 定稿，权威设计见 WEAPON_SYSTEM.md）**：
##   一把法宝 = 一个**被动效果**（自动生效，等级 = 法宝等级）
##            + 一组**技能**（每场只能选 1 个，占用对应技能槽）
##   被动类型写在 passive 字段，player.gd 的 _apply_weapon_passive() 按此分发。
##   法宝升到 max_level 自动进入"进化形态"（各法宝节点的 evolve()）。
##
## 加法宝：这里加一条 + player._apply_weapon_passive()/_clear_weapon_passive()/_evolve_weapon() 各加分支
## 加技能：skills.gd 加一条 + player._run_skill_effect() 加分支
##
## kills_per_level 说明：斩妖经验**精确归属**给造成致命一击的法宝（见 mob.take_damage 的 source），
## 一把法宝只能拿到自己补刀的那部分斩妖数（4 把平分时约 1/4~1/3）。
## 所以这里的门槛是"归属精确化之后"的数值——2026-09-22 由 100/120/120/150 下调到下面这组。

static var MAX_SLOTS: int = DB.value("weapons", "MAX_SLOTS")

static var LIST: Array = DB.value("weapons", "LIST")

## 材料定义（升级消耗）
static var MATERIALS: Dictionary = DB.value("weapons", "MATERIALS")


static func get_def(id: String) -> Dictionary:
	for w in LIST:
		if w["id"] == id:
			return w
	return {}


static func material_name(id: String) -> String:
	var m: Dictionary = MATERIALS.get(id, {})
	return m.get("name", id)


## 升到下一级要多少材料（每级递增）
static func upgrade_cost(def: Dictionary, level: int) -> int:
	return int(def.get("base_cost", 5)) * level


## 该法宝是否已满级
static func is_maxed(def: Dictionary, level: int) -> bool:
	return level >= int(def.get("max_level", 5))
