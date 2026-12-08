class_name Upgrades

const DB = preload("res://scripts/autoload/ConfigDB.gd")

## 升级三选一的卡池（P6 起**只出属性卡**）。
## 法宝不再从这里出——法宝改为**掉落物**，见 weapons.gd / WEAPON_SYSTEM.md。
## 想加属性卡：这里加一条，player.gd 里加一个 match 分支即可。

static var LIST: Array = DB.value("upgrades", "LIST")