class_name Skills

const DB = preload("res://scripts/autoload/ConfigDB.gd")

## 主动技能表（P6 技能系统）。
## 每个技能：id / 名称 / 图标 / 耗蓝 / 冷却 / 描述 / 触发方式。
## 想加技能：这里加一条，player.gd 的 cast_skill() 加一个分支。
##
## 设计（与用户确认）：
## - 技能槽最多 4 个，键位 1/2/3/4
## - 施放消耗蓝条（Balance.MANA_*）
## - 法宝掉落获得，每把法宝自带技能；法宝可升级
## - 两个技能可融合成融合技能（见 FUSIONS，后续实现）

static var LIST: Array = DB.value("skills", "LIST")


## 取某个技能所属的法宝 id（融合技能返回空串）
static func weapon_of_skill(skill_id: String) -> String:
	for w in Weapons.LIST:
		if skill_id in w.get("skills", []):
			return str(w["id"])
	return ""


## 某件法宝**当前可换**的神通：自带技能 + 已满足条件的融合神通。
## 乾坤袋与 player.set_active_skill 都走它，保证"能不能选"只有一处判定。
static func available_for(player: Node, weapon_id: String) -> Array:
	return player.available_skills(weapon_id)


## 是不是融合神通（乾坤袋用来标"融合"字样）
static func is_fusion(skill_id: String) -> bool:
	for f in FUSIONS:
		if str(f["result"]) == skill_id:
			return true
	return false


## 按 id 取技能定义（找不到返回空字典）
static func get_def(id: String) -> Dictionary:
	for s in LIST:
		if s["id"] == id:
			return s
	return {}


## 技能是否存在于表中
static func has(id: String) -> bool:
	return not get_def(id).is_empty()


## 融合技能表（P6 后续实现）：两个技能同时装备时可融合。
## result 指向 LIST 里的某个技能 id，或后续单独扩展。
static var FUSIONS: Array = DB.value("skills", "FUSIONS")