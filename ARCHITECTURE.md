# 《不退》项目架构

项目使用 Godot 4.7 的 Compatibility 渲染器。启动场景是 `main_menu.tscn`，战斗场景是 `survivors_game.tscn`。战斗视口为 1920×1080。

## 运行时分层

| 目录 | 职责 |
|---|---|
| `data/` | 平衡、身份、法宝、神通、悟道与坊市、妖物、成就、地图模板，共 8 张 JSON 表 |
| `scripts/autoload/` | `ConfigDB` 校验并提供只读数据，`AssetRegistry` 读取素材清单，`EventBus` 发布运行时事件。存档、音频、特效与转场由独立服务管理 |
| `scripts/core/` | `RunState`、`PlayerStats`、`LoadoutManager`、`SkillSystem`、`WaveDirector`、`LootDirector`、`CombatResolver`、`AchievementEngine`、`PauseStack`。这些逻辑不依赖场景树 |
| `scripts/systems/` | `GameSession` 负责组装单局、驱动波次与统一结算，`ChunkMapSystem` 管分块加载和碎瓦，`SkillExecutor` 注册并执行 14 门神通，`weapons/` 是 6 种法宝的独立被动 |
| `scripts/entities/` | 玩家、敌人、弹体、火域与掉落节点。`HeroVisual`、`EnemyVisual` 负责动画与落地，`EnemyAbilityController`、`BossAiController` 负责敌人的状态切换 |
| `scripts/ui/` | 主菜单、坊市、设置、成就、HUD、触控、乾坤袋、升级、暂停和胜负结算 |
| `assets/` 与 `shaders/` | 资源清单、水墨贴图、国风音频、暗角与受击着色器，参见 [素材清单](ASSETS.md) |

## 战斗数据流

- 身份与难度在单局开始时确定。玩家以本命飞剑开局，守山人起手四阶，其余身份起手三阶并带各自的签名法宝。`characters.json` 的 `starting_skill` 决定开局唯一的主动神通，放在键位 `1`。
- `weapons.json` 中的 `active_skill_character` 指定法宝主动神通的专属身份。被动始终随法宝生效。装备和融合条件使用同一套身份限制。
- 法宝效果通过 `configure`、`evolve`、`deactivate` 与配装同步。法宝栏和主动神通键位独立管理。新法宝使用空闲键位，替换时继承原法宝已分配的键位。冷却按神通与槽位记录，伤害来源取实际施法键位所属的法宝。失去融合条件时，对应键位回到该法宝的默认神通。
- 受击交给 `CombatResolver` 计算。单次致命伤害使用该次来源。无来源时给当前持有法宝补记斩妖，已卸下的具名来源不会误记给新法宝。分裂子体无掉落和经验。
- 地图模板为 16×16，世界格保持 64 像素，图集以 128 像素切片。玩家身边流式加载分块，蛮石傀和妖王撞碎的格子在同一局中保持破坏状态。
- 波次、妖王、战斗事件和玩家变化由 `EventBus` 广播。胜利条件为守夜 900 秒或击破 5 尊妖王。结算只写入一次，胜负页使用结算快照。
- `PauseStack` 按原因计数。暂停菜单、乾坤袋、替换、升级和结算只释放各自持有的暂停。黑场完成切换时恢复场景运行。
- `SaveService` 保持 `user://records.json` 和原项目自定义存档目录。读取旧版时迁移至 schema v2，保留未知字段。旧设置中大于 1.5 的百分数换算成比例，抖动和两类音量写为 0–1.5。保存先写临时文件，再替换目标文件。

## 引擎契约

- 物理层 1 为玩家，2 为敌人，3 为障碍。普通飞剑和法宝弹体只检测敌人。
- 物理信号中的伤害、掉落奖励和可能改变碰撞的动作延迟到物理查询之后。共享的碰撞圆在修改前复制。
- CanvasLayer 为世界 0、HUD 10、全屏闪 12、触控 20、乾坤袋 25、战斗弹窗 30、场景转场 128。结算隐藏战斗 HUD 和触控。
- 所有相机抖动与定帧统一经 `VfxService`。相机翻滚为 0。高频闪光复用节点，全屏闪复用一块遮罩。
- 新增场景连接前确认父节点先于子节点声明。从 JSON 或字典接收值时显式声明结果类型。

## 回归检查

```sh
godot --headless --path . --import
godot --headless --path . --script res://tests/test_core_backend.gd
godot --headless --path . --script res://tests/test_asset_contract.gd
godot --headless --path . --script res://tests/test_smoke_run.gd
python tools/qa/loop_judge.py
```

可用 `GODOT_BIN` 指定引擎。QA 门禁使用 Python 的 Pillow 与 fontTools；涉及存档的回归在隔离目录执行。300 帧战斗检查覆盖起手法宝、妖王、升级、法宝替换的取消和确认。原有回归还覆盖六件法宝、十四门神通、四种身份、设定、成就和模拟触屏。
