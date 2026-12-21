# 素材来源与版本记录

## 当前角色与字体

- [史莱姆图集](characters/player_slime/player_slime_sheet_v1.png) 由图像生成工具辅助制作并手工调整。[玩家场景](../scenes/entities/player.tscn) 通过 SpriteFrames 配置待机、行走、施法与死亡，受击时角色短暂变红。
- [七种法杖](weapons/) 使用图像生成工具辅助制作。角色和法杖分层绘制，[角色脚本](../scripts/entities/player.gd) 按动作帧调整触手握持位置和旋转角度。
- 当前界面使用霞鹜臻楷 GB，随附 [SIL Open Font License 1.1](fonts/LXGWZhenKai/OFL.txt)。旧角色和旧字体保留在仓库中，当前 Android 导出预设排除了这两组旧素材。

## 早期第三方特效

本目录中的第一批正式素材于 2026-08-12 从用户桌面的“素材”目录复制到项目。当前版本仍使用：

- `effects/projetilNew.png`
- `effects/Thunder.png`

早期 `MAGE.png`、血怪原始分帧和被新版替代的对比素材已移入本机 `archive/legacy/`，不再参与运行或提交到Git。

复制过程没有修改桌面原文件。桌面的“素材”目录及所检查的相邻解压目录中没有发现明确的
license/readme 文本，因此本文件不推断授权条款。发布游戏前应回到素材下载页面核对并保存
各资源的许可证和署名要求。

## 2026-08-23 自绘怪物动画

以下素材使用 Codex 内置图像生成工具为本项目生成。初版在运行时按规则网格切帧，当前的怪物动画以各自场景里的 SpriteFrames 为准。

- `enemies/animated/blood_monster_sheet.png`
- `enemies/animated/dark_mage_sheet.png`
- `enemies/animated/skeleton_archer_sheet.png`
- `enemies/animated/magma_monster_sheet.png`
- `effects/enemy/enemy_attack_effects_sheet.png`

角色图统一采用4列×4行：待机、移动、攻击、死亡，每行4帧；受击效果由代码叠加红闪。特效图采用4列×3行，依次为紫色魔法弹、箭矢尾迹和岩浆冲击圈。核心提示词为“16-bit fantasy dungeon pixel art、top-down roguelite、chunky dark outline、limited palette、genuine transparent alpha”，并分别加入各怪物外形与动作约束。

## 2026-08-24 自绘房间与宝箱素材

当前保留并接入 Godot 的房间基础素材包括：

- `environment/dungeon_wall_tile.png`：带浅色斜面和砖缝的蓝灰围墙，用于边界与障碍物。

素材共同约束为“16-bit top-down dungeon roguelite pixel art、crisp nearest-neighbor edges、dark slate palette、no text”。被规则方砖、动态法阵和正面宝箱替换的旧版本已移入本机归档。

## 2026-08-24 低眩晕方砖与正面宝箱修订

根据平板实机观感，当前运行时使用规则方砖地板和正面宝箱，围墙使用 `environment/dungeon_wall_tile.png`：

- `environment/dungeon_floor_square_tiles.png`：规则8×8深蓝灰低对比方砖，不含裂纹和不规则铺石。
- `props/chest_front_sheet.png`：正面、对称的4列×3行宝箱动画，真实透明通道。

两张参考图只用于确定“正面宝箱视角”和“规则方砖地牢风格”，没有复制其中的UI、角色或弹幕。最终提示词强调 straight-on front view、identical anchor、genuine transparent alpha，以及 clean square grid、low contrast、no cracks/no visual noise。素材使用 Codex 内置图像生成工具完成。

## 2026-08-24 掉落物、仆从与传送门素材

以下最终素材使用 Codex 内置图像生成工具制作；生成原图保留在工具生成目录，项目内保存接入 Godot 的副本：

- `props/health_potion.png`：透明背景红色治疗药瓶，瓶身带浅色治疗十字。
- `props/currency_pickups_sheet.png`：单行三列图集，依次为银币、金币和青蓝钻石。
- `characters/companion/knight_companion_sheet.png`：4列×4行骑士仆从动画，依次为待机、移动、攻击和死亡，每行4帧；受伤红闪由代码叠加。
- `effects/portal/room_portal_sheet.png`：4列×2行传送门动画，上行为待机漩涡，下行为收缩、增亮和爆发的启动过程，每行4帧。

最终提示词统一约束为 16-bit top-down fantasy roguelike pixel art、crisp nearest-neighbor edges、limited blue/violet dungeon palette 和 genuine transparent alpha。掉落物强调单体轮廓和小尺寸可读性；仆从强调每格相同锚点、盾剑骑士外形和四行动作；传送门强调紧凑椭圆漩涡、透明单元格间隙以及无地板、无文字、无矩形光雾。传送门第一次生成结果因低透明度蓝色雾幕未采用，最终接入版本重新生成并通过透明通道检查。

## 2026-08-24 初始房间动态法阵

- `effects/hub/hub_magic_circles_sheet.png`：4列×2行透明动画图集。上行为绿色与青色的“成长法阵”，包含叶片、生命符号和旋转光点；下行为蓝紫与金色的“星术法阵”，包含星形、月相和轨道光点。每行4帧循环。

素材使用 Codex 内置图像生成工具制作，最终提示词强调 directly top-down floor magic circle、16-bit fantasy dungeon pixel art、identical center anchor、genuine transparent alpha、no table/no pedestal/no text，以及单元格边缘无矩形光雾。生成结果通过RGBA透明通道和边缘透明度检查后复制进项目，原始生成文件继续保留在 Codex 生成目录。

## 2026-08-25 羊皮纸菜单与中文字体

- `ui/parchment_menu_panel_dark.png`：与暗色地牢匹配的横向像素羊皮纸菜单底图，中央无文字并保留真实透明背景。
- `fonts/MaShanZheng/MaShanZheng-Regular.ttf`：Ma Shan Zheng 中文字体，来自 Google Fonts 官方 `googlefonts/mashanzheng` 仓库。
- `fonts/MaShanZheng/OFL.txt`：字体随附的 SIL Open Font License 1.1 原文。

羊皮纸使用 Codex 内置图像生成工具制作。最终版本降低整体亮度，以现有蓝灰地牢墙、正面宝箱和双法阵为风格参考，要求 dark aged parchment、dark walnut frame、dark blue steel brackets、subtle gold/cyan runes、75% clean text-safe center、genuine transparent RGBA，以及无文字、按钮、人物和水印。Godot 中的中文、按钮和状态色均为实时UI，不烘焙进图片。

## 2026-08-25 至 2026-08-26 角色、武器效果与精英特效

- `characters/mage/wizard_body_sheet_v3.png` 与 `wizard_cast_sheet_v4.png` 记录了旧版白胡子魔法师的待机、移动、死亡和举杖施法动画。
- `effects/weapons/`：星砂弹丸、陨星、星灵球和怪物状态效果。
- `effects/enemy/elite_lava_puddle_sheet.png`：精英岩浆怪留下的循环岩浆动画。
- `ui/action_buttons_dark_sheet.png`：左看、右看和咬牙操作按钮的暗色像素界面素材。

以上素材均以统一的16-bit暗色地牢像素风、真实透明通道和稳定单元格锚点为核心约束。
