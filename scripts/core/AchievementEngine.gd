class_name Achievements

const DB = preload("res://scripts/autoload/ConfigDB.gd")

## 成就表（P7）：用**累计统计**而不是单局数据来解锁——这样才能鼓励玩家反复来打。
## 统计存在存档的 stats 字典里（save.gd），已解锁的 id 存在 unlocked 数组里。
##
## 加成就 = 这里加一行（stat 指向 stats 里的键，或 records 里的 best_time/best_level）。
## 解锁时机：每局结算时 SaveGame.submit_run() 统一评估（见 save.gd）。

static var LIST: Array = DB.value("achievements", "LIST")


static func get_def(id: String) -> Dictionary:
	for a in LIST:
		if str(a["id"]) == id:
			return a
	return {}


## 某个成就当前的进度值（records 里的 best_* 与 stats 里的累计值分开取）
static func progress(stats: Dictionary, records: Dictionary, def: Dictionary) -> int:
	var key: String = str(def.get("stat", ""))
	if key == "best_time":
		return int(float(records.get("best_time", 0.0)))
	if key == "best_level":
		return int(records.get("best_level", 0))
	if key == "character_count":
		var chars: Variant = stats.get("characters", [])
		return (chars as Array).size() if chars is Array else 0
	return int(stats.get(key, 0))


## 当前满足条件的所有成就 id
static func satisfied(stats: Dictionary, records: Dictionary) -> Array:
	var out: Array = []
	for a in LIST:
		if progress(stats, records, a) >= int(a["target"]):
			out.append(str(a["id"]))
	return out


## 这次新解锁的 id（已解锁的不重复给）
static func new_unlocks(stats: Dictionary, records: Dictionary, unlocked: Array) -> Array:
	var out: Array = []
	for id in satisfied(stats, records):
		if not unlocked.has(id):
			out.append(id)
	return out


## 把 id 列表转成"名字串"（结算界面显示用）
static func names_of(ids: Array) -> String:
	var names: Array = []
	for id in ids:
		var def := get_def(str(id))
		names.append(str(def.get("name", id)))
	return "、".join(names)


static func accumulate(previous: Dictionary, kills: int, survived: float, coins: int, extra: Dictionary) -> Dictionary:
	var stats: Dictionary = previous.duplicate(true)
	stats["runs"] = int(stats.get("runs", 0)) + 1
	stats["total_kills"] = int(stats.get("total_kills", 0)) + kills
	stats["total_time"] = float(stats.get("total_time", 0.0)) + survived
	stats["coins_earned"] = int(stats.get("coins_earned", 0)) + coins
	stats["total_boss"] = int(stats.get("total_boss", 0)) + int(extra.get("boss", 0))
	var run_weapons: Array = extra.get("weapons", [])
	stats["max_weapons"] = maxi(int(stats.get("max_weapons", 0)), run_weapons.size())
	stats["max_weapon_level"] = maxi(int(stats.get("max_weapon_level", 0)), int(extra.get("max_weapon_level", 0)))
	if bool(extra.get("win", false)):
		stats["wins"] = int(stats.get("wins", 0)) + 1
	var chars: Array = stats.get("characters", [])
	var ch: String = str(extra.get("character", ""))
	if ch != "" and not chars.has(ch):
		chars.append(ch)
	stats["characters"] = chars
	return stats
