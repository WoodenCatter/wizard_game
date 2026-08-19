# 耳机插件接入约定（第四阶段）

> 真实 Naoyun BLE 实现与服务器边界见 `res://docs/naoyun_ble_architecture.md`；Android 插件源码位于 `res://native/naoyun_bci_plugin/`。

游戏逻辑只监听 `InputRouter`，真实 Android 插件统一通过自动加载节点
`HeadsetBridge` 接入。以后替换蓝牙、信号处理或 ONNX 模型时，不要直接调用技能代码。

## 动作结果

插件完成一次分类后调用：

```gdscript
HeadsetBridge.submit_external_classification({
    "action": "look_left",
    "class_id": 2,
    "confidence": 0.86,
    "capture_start_msec": 120000,
    "capture_end_msec": 120800,
    "result_msec": 121200,
    "event_id": "device-session-42",
    "source": "android_ble_plugin",
})
```

`action` 是唯一具有业务含义的字段，只允许：

- `rest`：无动作，不触发游戏操作
- `clench`：咬牙
- `look_left`：左看
- `look_right`：右看

当前输入法参考项目使用的模型编号是 `0=rest、1=clench、2=look_left、3=look_right`，
但游戏不会依赖编号顺序。`event_id` 在一次连接会话内必须唯一；重复结果会被忽略。
低于玩家设置中“识别置信度门槛”的结果也会被忽略。

## 连接与提示阶段

真实插件开始工作时调用：

```gdscript
HeadsetBridge.set_external_source_active(true)
HeadsetBridge.update_connection_state("connected", "设备名称")
```

每轮开始时通知游戏，用于同步 HUD、工作台和设置页的三点节奏提示：

```gdscript
HeadsetBridge.notify_external_round_phase("capture", round_id, 0.8)
HeadsetBridge.notify_external_round_phase("analyze", round_id, 0.4)
```

断开连接时调用：

```gdscript
HeadsetBridge.update_connection_state("disconnected", "连接已断开")
HeadsetBridge.set_external_source_active(false)
```

推荐状态名为 `scanning、connecting、connected、disconnected、error`。连接状态只用于显示，
不会直接触发玩家动作。

当前 Naoyun 插件实际使用的状态名为 `idle、scanning、connecting、initializing、ready、disconnected、permission_required、error`。只有收到计数匹配的双耳数据后才进入 `ready`。

## 线程要求

Android 插件收到蓝牙或推理回调后，应切回 Godot 主线程再调用以上方法。插件负责采集和推理，
`HeadsetBridge` 负责动作名校验、置信度过滤、事件去重和转发。
