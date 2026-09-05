# 魔法师游戏与 inputds 的集成说明

## 一句话概括

`inputds` 负责连接耳机、接收脑电数据并完成动作识别；Godot 游戏只接收“左看、右看、咬牙”三个已经分类完成的动作。两者最终由 Gradle 打进同一个 APK。

## AAR 与 PCK 分别是什么

- **AAR（Android Archive）**：Android 的库文件。这里使用 Godot 4.7.1 的 Android AAR，提供 Godot 引擎、Android Activity 基类和原生运行库。AAR 本身不能单独安装。
- **PCK（Godot Pack）**：Godot 的游戏内容包，包含场景、导出后的脚本、贴图、字体、音频和项目设置。本项目导出为 `wizard_game.pck`。
- **APK**：最终可以安装到平板的应用。Gradle 会把 inputds、Godot AAR 和 `wizard_game.pck` 一起打入同一个 APK。

因此，本方案不是把两个 APK 套在一起，也不需要单独安装“游戏插件”。

## 数据流

```text
Naoyun BLE 耳机
    ↓ 原始双耳采样数据
inputds：蓝牙、预处理、模型推理
    ↓ ControlSignal
WizardGameInputBus
    ↓
InputDsGameBridgePlugin（Android/Kotlin → Godot）
    ↓ look_left / look_right / clench
HeadsetBridge → InputRouter
    ↓
技能、菜单选择和交互
```

1. `BciController` 使用 inputds 原有的蓝牙和识别流程得到 `ControlSignal`。
2. 游戏运行时，`WizardGameInputBus` 将动作交给游戏；游戏未运行时，动作仍由输入法主页、迷宫等原有模块处理。
3. `InputDsGameBridgePlugin` 把 Kotlin 枚举转换成稳定的语义动作：`look_left`、`look_right`、`clench`。
4. 插件通过 Godot 信号传递一段 JSON。JSON 还带有动作编号、置信度、时间和事件 ID，便于过滤低置信度或重复事件。
5. Godot 中的 `HeadsetBridge` 只监听最终动作，不连接蓝牙、不处理原始脑电波，也不运行分类模型。
6. `InputRouter` 将耳机动作和屏幕测试按钮统一成相同的游戏输入，所以游戏逻辑不需要区分动作来自耳机还是触摸屏。

## 为什么采用这种分工

- 耳机协议、采集与模型都集中在 inputds，避免在 Godot 中复制一套复杂且容易失配的代码。
- 游戏只依赖三个稳定动作接口；以后学长更新模型，只要动作名称不变，游戏通常不需要修改。
- 原始脑电数据不会进入游戏逻辑，模块边界更清晰，也更便于调试和汇报。
- 没有耳机时，Godot 的轮盘和三个触屏按钮仍可正常测试游戏。

## Android 中如何启动游戏

inputds 主界面的“魔法师游戏”位于“迷宫游戏”和“音乐”之间。用户选择它后：

1. `MainActivity` 启动 `WizardGameActivity`。
2. `WizardGameActivity` 创建 Godot 引擎，并用 `--main-pack res://wizard_game.pck` 指定游戏内容包。
3. Activity 注册 `InputDsGameBridgePlugin`，使 Godot 能发现名为 `InputDsGameBridge` 的宿主接口。
4. 游戏结束或选择“返回输入法主界面”时，插件关闭游戏 Activity，回到 inputds 主界面。

它在界面上是一个独立模块，在安装和发布上仍是同一个应用、同一个 APK。

## 游戏更新流程

大部分游戏更新不需要修改 inputds 源码：

1. 在 Godot 工程中制作并测试游戏。
2. 运行 `tools/export_wizard_game.ps1`。
3. 脚本将当前游戏导出到 `inputds/app/src/main/assets/wizard_game.pck`。
4. 在 inputds 中运行 Gradle `assembleDebug` 或使用 Android Studio 构建 APK。
5. 将新 APK 安装到平板测试。

只有以下情况通常需要修改宿主代码：

- 新增“左看、右看、咬牙”之外的动作类型；
- 更换 Godot 大版本，导致 AAR 接口发生变化；
- 需要让游戏读取原始波形或训练数据，而不只是最终识别动作。

## 当前构建验证

- Godot 版本：4.7.1
- 目标 ABI：ARM64 (`arm64-v8a`)
- 游戏 PCK：约 29.04 MiB
- 调试 APK：约 151.10 MiB
- APK 已确认包含 `assets/wizard_game.pck` 和 `lib/arm64-v8a/libgodot_android.so`
- inputds 单元测试与 `assembleDebug` 均已通过
