# Wizard Game 与 inputds 的 Android 集成

`inputds` 负责连接耳机、接收脑电数据并完成动作识别。Godot 游戏接收“左看、右看、咬牙”三个已经分类完成的动作。两者最终由 Gradle 打进同一个 APK。宿主工程单独维护，本仓库提供游戏内容、Godot 侧接口与导出脚本。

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
4. 插件通过 Godot 信号传递[动作 JSON](headset_plugin_contract.md)。宿主已经筛选了识别结果，当前 `confidence` 是占位值。游戏只按事件 ID 去重，不再按置信度过滤。
5. Godot 中的 `HeadsetBridge` 只监听最终动作，不连接蓝牙、不处理原始脑电波，也不运行分类模型。
6. `InputRouter` 将耳机、触屏按钮和键盘产生的三个动作统一分发给游戏。连续移动由轮盘或方向键单独提供。

## 为什么采用这种分工

- 耳机协议、采集与模型都集中在 inputds，避免在 Godot 中复制一套复杂且容易失配的代码。
- 只要动作协议保持兼容，宿主更新识别模型时通常不需要修改游戏。
- 可以用[模拟事件](../tests/stage4_smoke.gd)单独验证游戏端的去重与菜单响应，无需原始脑电数据。
- 没有耳机时，Godot 的轮盘和三个触屏按钮仍可正常测试游戏。

## Android 中如何启动游戏

inputds 主界面的“魔法师游戏”位于“迷宫游戏”和“音乐”之间。用户选择它后：

1. `MainActivity` 启动 `WizardGameActivity`。
2. `WizardGameActivity` 创建 Godot 引擎，并用 `--main-pack res://wizard_game.pck` 指定游戏内容包。
3. Activity 注册 `InputDsGameBridgePlugin`，使 Godot 能发现名为 `InputDsGameBridge` 的宿主接口。
4. 用户在暂停菜单选择“退出游戏”时，插件关闭游戏 Activity，回到 inputds 主界面。

它在界面上是一个独立模块，在安装和发布上仍是同一个应用、同一个 APK。

## 游戏更新流程

先确认宿主已经接入匹配版本的 Godot AAR、游戏 Activity 和动作桥。用 Godot 4.7.1 导入游戏项目，安装对应的 Android 导出模板，保留 [Android Debug 导出预设](../export_presets.cfg)。

从游戏项目根目录打开 PowerShell，按实际位置替换示例中的两个路径。执行[脚本](../tools/export_wizard_game.ps1)会更新宿主目录下的 `app/src/main/assets/wizard_game.pck`。

```powershell
.\tools\export_wizard_game.ps1 -GodotConsole "C:\Godot\Godot_v4.7.1-stable_win64_console.exe" -InputDsProject "..\inputds"
```

导出成功后，在宿主项目根目录执行 `.\gradlew.bat assembleDebug` 或使用 Android Studio 构建。更新游戏内容时要重新导出 PCK，再构建宿主 APK。

## 验证集成

1. 用 APK Analyzer 查看 APK，对 ARM64 构建检查 `assets/wizard_game.pck` 和 `lib/arm64-v8a/libgodot_android.so`。
2. 从宿主主页进入游戏，先用触屏完成引导和一次房间切换，验证资源与游戏逻辑。
3. 在宿主连接耳机，再检查左右动作能否导航、咬牙能否确认，以及退出游戏后宿主能否重新接收动作。
