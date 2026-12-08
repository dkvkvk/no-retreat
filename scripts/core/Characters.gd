class_name Characters

const DB = preload("res://scripts/autoload/ConfigDB.gd")

## 身份表（P8 多角色）：每个身份 = 一套属性偏向 + 一件**签名法宝** + 一张**专属行走表**。
##
## 设计约定（2026-10-01 用户要求"武器与角色绑定"）：
##   · 本命飞剑是每个身份都自带的基础法宝（没有它就没有自动攻击，开局会没法玩）；
##   · 每个身份再带一件**签名法宝**：选角色即选武器，进游戏不再弹"选法宝"面板；
##   · 每个身份有自己的行走表 `sheet`；素材没到位时自动退回共用表 + 配色 tint 顶着，
##     所以"加表"是纯增量，不阻塞玩法。
##
## 行走表规格与共用表一致（4×4、每格 16px）：列 = 朝向（下 0 / 上 1 / 左 2 / 右 3），行 0-3 = 行走帧。
## ⚠️ 代码里"右向"是**镜像左向列**（见 hero.gd），所以 col3 可以留空/复制左列；
##    真正要紧的是 col0 / col1 / col2 三列各自帧间自洽。
## 提示词见 XIANXIA_ART_PROMPTS.md 第八节 B 组（实测：**一次只要一列 4 帧**才画得准，由我拼表）。

const DEFAULT_ID := "shou_shan"

static var LIST: Array = DB.characters()


static func get_def(id: String) -> Dictionary:
	for c in LIST:
		if str(c["id"]) == id:
			return c
	return LIST[0]


static func has(id: String) -> bool:
	for c in LIST:
		if str(c["id"]) == id:
			return true
	return false


## 当前身份（存档里没有或写了个不存在的 id 时，退回默认）
static func current_id() -> String:
	var id: String = SaveGame.get_character()
	return id if has(id) else DEFAULT_ID


static func current_def() -> Dictionary:
	return get_def(current_id())
