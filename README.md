# Wizard Game · 单手操控的地牢冒险

**一只手控制走位，左看召唤闪电，右看开启狂暴，咬牙换上刚掉落的法杖。**

<p align="center">
  <img src="docs/gameplay.gif" width="720" alt="18 秒实机演示，蓝色史莱姆躲开砸地和毒池，使用闪电、反射激光和陨星攻击敌人">
  <br>
  <em>第 3～5 房实机演示 · 约第 7 秒，棱镜法杖的光束沿墙面连续反射，横穿战场。</em>
</p>

这是一款用 **Godot 4.7.1 和 GDScript** 开发的 2D Roguelite。玩家操控一只挥舞法杖的[蓝色史莱姆](assets/characters/player_slime/player_slime_sheet_v1.png)，在随机生成的地牢里躲开箭雨、引导怪群、寻找下一扇传送门。法杖会自动攻击射程内最近且没有被墙挡住的敌人。站在哪里，决定了下一发打向谁。

为了让只能用一只手操作平板的玩家也能边移动边施法，游戏把移动交给浮动轮盘，把技能、交互和菜单导航交给三个动作。Android 版可以接收脑电耳机配套应用识别出的动作。**没有耳机也能玩**，电脑上用键盘即可体验完整的战斗和成长系统。

<p align="center">
  <a href="assets/weapons/glintstone_staff.png"><img src="assets/weapons/glintstone_staff.png" width="12%" alt="辉石法杖"></a>
  <a href="assets/weapons/frost_staff.png"><img src="assets/weapons/frost_staff.png" width="12%" alt="寒冰法杖"></a>
  <a href="assets/weapons/ember_staff.png"><img src="assets/weapons/ember_staff.png" width="12%" alt="烬火法杖"></a>
  <a href="assets/weapons/scatter_staff.png"><img src="assets/weapons/scatter_staff.png" width="12%" alt="星砂霰杖"></a>
  <a href="assets/weapons/prism_staff.png"><img src="assets/weapons/prism_staff.png" width="12%" alt="棱镜法杖"></a>
  <a href="assets/weapons/meteor_staff.png"><img src="assets/weapons/meteor_staff.png" width="12%" alt="陨星法杖"></a>
  <a href="assets/weapons/familiar_staff.png"><img src="assets/weapons/familiar_staff.png" width="12%" alt="星灵法杖"></a>
</p>

<p align="center"><b>7 种法杖 · 4 档稀有度 · 6 种技能任选 2 种 · 6 类敌人与各自的精英变体</b></p>

## 快速试玩

```bash
git clone https://github.com/WoodenCatter/wizard_game.git
cd wizard_game
```

1. 用 Godot 4.7.1 导入根目录的 [project.godot](project.godot)，等待首次资源导入完成，按 `F5` 运行。
2. 首次进入时，按 `E` 翻页和前进，按 `Q` 返回，按空格切换轮盘位置、模式和难度。选择 **简单难度** 可直接解锁全部技能。
3. 到“准备开始冒险”页按 **`E` 保存并进入**。从两个法阵之间往右下方走，靠近传送门按空格进入第一个战斗房。

| 键盘 | 平板操作 | 战斗与探索 | 菜单 |
| --- | --- | --- | --- |
| WASD / 方向键 | 浮动轮盘 | 移动、躲避、调整射击角度 | — |
| Q | 左看 | 左槽技能，默认「闪电」 | 上一项 |
| E | 右看 | 右槽技能，默认「狂暴」 | 下一项 |
| 空格 | 咬牙 | 开箱、换杖、喝药、进入传送门 | 确认 |
| Esc | 暂停按钮 | 暂停游戏 | — |

平板上的三个动作都可以直接点按。双手模式把按钮放在轮盘对侧，耳机模式把技能提示分放在屏幕左右，方便对照动作方向。

## 少按几个键，保留哪些战斗选择？

**走位也是瞄准。** 拿着棱镜法杖时，可以绕到怪群侧面，让第一束光穿过一排敌人，再借墙面反射击中另一排。C、B、A、S 四档法杖分别反射 0、1、2、3 次。换成星砂霰杖后，每颗弹丸命中第一个敌人就消失，靠近目标能让更多弹丸打在它身上。

**受伤会改变打法。** 星灵法杖召唤的光球既能攻击，也能替你挡下伤害。每挡一次就少一颗，全部耗尽时法杖暂时停火。战斗中每 20 秒补满一次。等待补充时，可以用「瞬移」脱离包围，也可以召唤「仆从」继续攻击。

**每次清场都有选择。** 每间战斗房随机生成障碍与 2～4 波敌人。骷髅弓箭手提前锁定射线，毒师用毒池封路，黑暗炮台持续旋转射击。清场后可以开箱、换杖，再进入下一关。偶尔还会多出一扇灰黑色传送门，通往只有精英敌人的「神秘的房间」。

**这次冒险结束，成长会留下。** 战败后回到初始房间，重新拿起 C 级辉石法杖。积攒的货币可以用来提升属性、解锁和升级技能。在星术法阵从闪电、狂暴、嗜血、仆从、瞬移、硬化中选两种装备，再试着打破远征纪念碑上的最深房间记录。

<details>
<summary>想快速试出反射激光和精英房？</summary>

进入普通战斗房，清场前按 `Esc`，点一下「下关：随机精英门」切换到强制出现。清场后再次暂停，点击测试法杖按钮，直到生成「棱镜法杖 A」。每次点击生成当前标注的法杖，按钮随即显示下一根。回到游戏，靠近掉落物按空格换杖，再进入灰黑色传送门。

</details>

## 单手操作设计

- **轮盘跟手走。** 按下所选一侧的移动区域，轮盘就出现在手指落点。松手后角色停下，轮盘留在原处，进入新房间时再复位。
- **动作反馈。** 左看、右看和咬牙的识别提示与对应按钮同色。技能冷却时，按钮从下往上逐渐点亮。
- **危险提前可见。** 新一波怪物出现前，地面先亮起标记。屏幕边缘指向视野外的敌人，清场后还会指向可开启的宝箱。

## 从输入到战斗判定

| 设计问题 | 实现与源码 |
| --- | --- |
| 同一个动作怎样控制菜单和战斗？ | [HeadsetBridge](scripts/core/headset_bridge.gd) 按事件 ID 去重，[InputRouter](scripts/core/input_router.gd) 统一分发三个动作。[主场景逻辑](scripts/gameplay/main.gd) 优先处理当前打开的菜单，避免翻页时误放技能。 |
| 激光的画面和命中判定怎样保持一致？ | [房间脚本](scripts/world/room_visual.gd) 计算墙面交点和法线。`_fire_piercing` 用同一组反射线段绘制光束并检测[实际碰撞形状](scripts/utils/collision_shape_hit_test.gd)，同一束光反复经过同一敌人只结算一次。 |
| 按一下瞬移，应该去哪里？ | [`_teleport_safety_score`](scripts/gameplay/main.gd) 评估房间中心和 96 个随机候选点，排除障碍物，再根据近战距离、飞行物轨迹、锁定箭道和砸地预警选择风险较低的落点。 |
| 怎样让七根法杖共用一套动画？ | [玩家场景](scenes/entities/player.tscn) 将史莱姆和武器分层。[角色脚本](scripts/entities/player.gd) 按动画帧更新触手的握持点与法杖角度，转身时同步镜像。[法杖配置](scripts/gameplay/weapon_catalog.gd) 集中维护武器贴图、效果参数和掉落权重。 |

## Android 与耳机接入

本仓库包含可独立运行的 Godot 游戏和接收动作的接口。**蓝牙连接、双耳信号处理和模型推理由外部 Android 项目 `inputds` 负责**。游戏只接收识别后的动作，无需访问原始信号。

```mermaid
flowchart LR
    A[Naoyun 耳机] --> B[inputds 动作识别] --> C[InputDsGameBridge]
    C --> D[HeadsetBridge]
    K[键盘与触屏动作按钮] --> D
    D --> E[InputRouter] --> F[菜单 / 技能 / 交互]
```

宿主通过 `classification_received` 发送 `look_left`、`look_right` 或 `clench`，可以随时触发。`rest` 不触发操作。移动方向由轮盘或键盘单独提供。

[导出脚本](tools/export_wizard_game.ps1) 将游戏内容打包为 `wizard_game.pck`。Gradle 将 PCK、Godot Android 引擎库（AAR）和宿主应用一起打进 APK。打开游戏时，宿主启动 Godot 加载 PCK。构建集成版需要另行准备宿主工程，桌面试玩无需 Android Studio。

[宿主集成与打包步骤](docs/inputds_host_integration.md) · [动作协议与示例数据](docs/headset_plugin_contract.md)

## 回归测试

[tests/](tests/) 包含 15 个 Godot 冒烟测试脚本，覆盖[动作去重与菜单路由](tests/stage4_smoke.gd)、[精英怪与反射光束](tests/stage11_elite_and_prism_smoke.gd)、[墙体和武器判定](tests/stage14_boundary_weapon_smoke.gd)、[首次引导与浮动轮盘](tests/stage15_accessibility_onboarding_smoke.gd)等场景。

首次用编辑器导入资源后，在项目根目录运行以下示例。请将 `godot` 换成本机的 Godot 4.7.1 可执行文件路径，保留末尾的 `-- --stage2-test` 以隔离正式存档。

```bash
godot --headless --path . --script res://tests/stage4_smoke.gd -- --stage2-test
```

## 素材与许可

角色和法杖等美术使用图像生成工具辅助制作，角色动画经过手工分帧与对齐。中文字体使用[霞鹜臻楷 GB](assets/fonts/LXGWZhenKai/OFL.txt)。部分第三方特效和音频的许可信息尚未补齐，复用或分发前请逐项核对。[素材来源记录](assets/README.md)
