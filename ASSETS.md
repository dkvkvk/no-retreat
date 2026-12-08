# 水墨素材与导入

当前使用用户提供的 `no-retreat-ink-wash-v1`。项目内的 [manifest.json](assets/manifest.json) 是素材 ID、文件、精灵表和世界尺寸的来源。

| 类别 | 数量 | 路径与用途 |
|---|---:|---|
| 角色 | 5 | `sprites/heroes/`，4 张 512×512 行走表与脚下阴影 |
| 妖物 | 5 | `sprites/mobs/`，4 种妖物和妖王，各为横排四帧 |
| 环境 | 2 | `sprites/ground/` 1024×1024 青石板，`sprites/tiles/` 768×128 六格图集 |
| 法宝弹体和掉落 | 13 | `sprites/projectiles/` 6 项，`sprites/drops/` 7 项 |
| 界面 | 34 | `ui/`，4 张头像、6 法宝、14 神通、5 悟道卡、4 背景、1 应用图标 |
| 特效 | 6 | `sprites/fx/`，光晕、星芒、火花、烟、水墨飞溅、斩击 |
| 音频 | 10 | `audio/bgm/` 2 首循环音乐，`audio/sfx/` 8 个事件音效 |

共 65 张 PNG 和 10 个 WAV。源素材包中的 `_preview/` 仅用于预览。背景原图均为 1920×1080，导入采用 Lossy WebP，质量 0.88。`bg.cover` 可在源项目加载，两套导出预设均排除封面与 `_preview/`。导出包含素材清单、8 张配置表和字体授权说明。

## 游戏中的尺寸

- 主角精灵表的列为下、上、左、右，首行为待机帧，各列四行为走路循环。右向使用原生第四列。
- 妖物使用四帧横表，移动方向跨过水平死区后切换镜像。飞行单位可以没有脚锚点，按配置回退到格底。
- `world_size` 指游戏中的宽高，`world_height` 以格子高度求等比缩放，`foot_y` 从格顶量到落脚位置。美术尺寸与碰撞判定分别由素材和数值表管理。
- 游戏统一使用 Linear 过滤。放入固定尺寸控件中的图标启用忽略原图最小尺寸，避免高清图片挤压 UI。
- 主题优先使用随游戏提供的 BuTui Serif SC 字体子集，系统中文衬线/黑体为补充回退。增改文案后使用 `python tools/subset_font.py --source <NotoSerifSC-VF.ttf>` 重建子集。

素材引用使用 `AssetRegistry.get_texture(asset_id)` 和 `AssetRegistry.get_audio(asset_id)`。`AssetRegistry` 在启动时报告必需项缺失，`test_asset_contract.gd` 校验 75 项均能被 Godot 加载，另外检查图集、帧数、世界尺寸和落地偏移。

素材包授权记录见 [NOTICE.md](NOTICE.md)。
