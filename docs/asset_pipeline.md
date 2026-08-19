# 第五阶段素材导入约定

项目逻辑分辨率为横屏 `1280 × 720`。灰盒场景会在正式素材缺失时自动显示，
因此可以逐个替换，不需要一次准备齐所有资源。

## 推荐目录

```text
assets/
  characters/wizard/
  enemies/slime/
  environment/dungeon/
  props/chest/
  props/workbench/
  ui/currencies/
  audio/bgm/
  audio/sfx/
```

## 图片要求

- 使用透明背景 PNG，不要带白色底色。
- 像素素材建议统一使用 16 或 32 像素网格，不要混用不同清晰度和透视角度。
- 同一张序列帧中的每帧画布必须完全相同，角色脚底位置保持一致。
- Godot 导入时关闭 Filter 和 Mipmaps，压缩模式使用 Lossless。
- 当前玩家和怪物场景已经使用 `VisualRoot/AnimatedSprite2D` 播放正式序列帧，
  并保留 `VisualRoot/AnimationPlayer` 作为以后制作缩放、抖动等复合动画的插槽。

第一批动画统一使用以下名称：

- `idle`：待机循环
- `walk`：移动循环
- `hit`：受伤，建议 0.1～0.25 秒
- `death`：死亡
- 宝箱额外使用 `open`

最低可用帧数建议：待机 2～4 帧、移动 4～8 帧、受伤 1～3 帧、死亡 4～8 帧。
如果素材提供上下左右四方向，请保留原始排列说明；当前灰盒接口先支持水平翻转，拿到素材后再绑定四方向动画。

## 场景位置

- 玩家：`scenes/entities/player.tscn`
- 怪物：`scenes/entities/enemy.tscn`
- 宝箱：`scenes/entities/chest.tscn`
- 钱币：`scenes/entities/currency_pickup.tscn`
- 房间：`scenes/world/graybox_room.tscn`

房间场景的 `ArtRoot` 已预留地面、墙壁、工作台和动画节点。后续如果使用 Kenney
Tileset，会在这里增加 `TileMapLayer`，无需修改战斗代码。

## 音频要求

- BGM 推荐 OGG，循环点处理完整，单曲不必过长。
- 短音效可以使用 WAV 或 OGG，开头和结尾不要保留大段静音。
- 所有音频通过 `AudioManager` 播放，不要直接在怪物脚本中创建常驻播放器。
- `Music` 与 `SFX` 音量已经进入永久设置，暂停游戏时两类音频都会暂停。
