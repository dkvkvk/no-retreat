class_name SaveGame
extends Node

const SAVE_PATH := "user://records.json"
const SCHEMA_VERSION := 2


func _ready() -> void:
	load_records()


static func load_records() -> Dictionary:
	return load_path(_record_path())


static func _record_path() -> String:
	var fixture: String = OS.get_environment("NO_RETREAT_QA_SAVE")
	return fixture if OS.has_feature("debug") and not fixture.is_empty() else SAVE_PATH


static func load_path(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return migrate({})
	var source: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not source is Dictionary:
		push_warning("SaveService: cannot read " + path)
		return migrate({})
	var result: Dictionary = migrate(source)
	if int(source.get("schema_version", 0)) < SCHEMA_VERSION:
		_write(result, path)
	return result


## Keep unrecognized fields for compatibility with older and newer versions.
static func migrate(source: Dictionary) -> Dictionary:
	var result: Dictionary = source.duplicate(true)
	var defaults := {
		"best_time": 0.0, "best_kills": 0, "best_level": 1, "coins": 0,
		"upgrades": {}, "stats": {}, "unlocked": [], "character": "", "settings": {},
	}
	for key: String in defaults:
		var baseline: Variant = defaults[key]
		var present: Variant = result.get(key)
		if baseline is float or baseline is int:
			if not (present is int or present is float):
				present = baseline
			result[key] = int(present) if baseline is int else float(present)
		elif typeof(present) != typeof(baseline):
			result[key] = baseline
	var previous: int = int(source.get("schema_version", 0))
	var settings: Dictionary = result["settings"]
	for key: String in ["shake", "music", "sfx"]:
		if not settings.has(key):
			continue
		var value: Variant = settings[key]
		if not (value is int or value is float):
			settings.erase(key)
			continue
		var normalized: float = float(value)
		if previous < SCHEMA_VERSION and normalized > 1.5:
			normalized /= 100.0
		settings[key] = clampf(normalized, 0.0, 1.5)
	result["schema_version"] = maxi(previous, SCHEMA_VERSION)
	return result


## 提交一局战绩：刷新最高纪录、把本局灵石存入余额。返回各项是否为新纪录。
static func submit_run(kills: int, survived: float, level: int, coins: int, extra := {}) -> Dictionary:
	var records := load_records()
	var new_flags := {"time": false, "kills": false, "level": false}
	if survived > records["best_time"]:
		records["best_time"] = survived
		new_flags["time"] = true
	if kills > records["best_kills"]:
		records["best_kills"] = kills
		new_flags["kills"] = true
	if level > records["best_level"]:
		records["best_level"] = level
		new_flags["level"] = true
	records["coins"] = int(records["coins"]) + coins

	var stats: Dictionary = Achievements.accumulate(records["stats"], kills, survived, coins, extra)
	records["stats"] = stats

	# ---- 成就评估（只在结算时做，避免每帧判）----
	var unlocked: Array = records["unlocked"]
	var newly: Array = Achievements.new_unlocks(stats, records, unlocked)
	for id in newly:
		unlocked.append(id)
	records["unlocked"] = unlocked

	_write(records)
	new_flags["unlocked"] = newly
	return new_flags


## 回填：把"已达标但没记进解锁列表"的成就补上（老存档在本功能上线前就达标的情况），
## 返回补完后的解锁列表。主菜单打开成就页时调用。
static func sync_achievements() -> Array:
	var records := load_records()
	var stats: Dictionary = records.get("stats", {})
	var unlocked: Array = records.get("unlocked", [])
	for id in Achievements.satisfied(stats if stats is Dictionary else {}, records):
		if not unlocked.has(id):
			unlocked.append(id)
	records["unlocked"] = unlocked
	_write(records)
	return unlocked


## 某强化的当前等级（0 = 未购买）
static func get_upgrade_level(id: String) -> int:
	var upgrades: Dictionary = load_records()["upgrades"]
	return int(upgrades.get(id, 0))


## 当前灵石余额
static func get_coins() -> int:
	return int(load_records()["coins"])


## 购买一级强化：校验等级上限与余额，成功扣款写盘返回 true
static func buy_upgrade(id: String) -> bool:
	var def: Dictionary = {}
	for entry in Balance.SHOP:
		if entry["id"] == id:
			def = entry
			break
	if def.is_empty():
		return false
	var records := load_records()
	var upgrades: Dictionary = records["upgrades"]
	var level := int(upgrades.get(id, 0))
	if level >= def["max"]:
		return false
	var cost: int = int(def["cost"]) * (level + 1)
	if int(records["coins"]) < cost:
		return false
	records["coins"] = int(records["coins"]) - cost
	upgrades[id] = level + 1
	records["upgrades"] = upgrades
	return _write(records)


## ---------- 身份（P7 多角色）----------

static func get_character() -> String:
	return String(load_records()["character"])


static func set_character(id: String) -> void:
	var records := load_records()
	records["character"] = id
	_write(records)


## ---------- 设置（P7 设置菜单）：音量、抖动强度等 ----------

static func get_settings() -> Dictionary:
	var s: Variant = load_records()["settings"]
	return s if s is Dictionary else {}


static func get_setting(key: String, fallback: Variant) -> Variant:
	var s: Dictionary = get_settings()
	return s[key] if s.has(key) else fallback


static func set_setting(key: String, value: Variant) -> void:
	var records := load_records()
	var s: Dictionary = records["settings"]
	s[key] = value
	records["settings"] = s
	if _write(migrate(records)):
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			var bus: Node = tree.root.get_node_or_null("EventBus")
			if bus != null:
				bus.settings_changed.emit()


static func get_stats() -> Dictionary:
	var s: Variant = load_records()["stats"]
	return s if s is Dictionary else {}


static func get_unlocked() -> Array:
	var u: Variant = load_records()["unlocked"]
	return u if u is Array else []


static func _write(records: Dictionary, path := "") -> bool:
	if path.is_empty():
		path = _record_path()
	var pending: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		push_error("SaveService: cannot write " + pending)
		return false
	file.store_string(JSON.stringify(records))
	file.flush()
	var error: Error = file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(pending, path)
	if error != OK:
		push_error("SaveService: cannot replace %s (error %d)" % [path, error])
		return false
	return true
