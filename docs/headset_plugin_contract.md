# inputds 宿主动作接口

游戏只监听 `InputRouter`。蓝牙连接、双耳数据、预处理和 ONNX 推理全部由 `inputds` 主程序负责，Godot 不包含耳机协议实现。

## Android 宿主插件

嵌入式 Godot 运行时由名为 `InputDsGameBridge` 的 host plugin 提供一个信号：

```text
classification_received(payload_json: String)
```

Godot 自动加载节点 `HeadsetBridge` 会连接该信号，并把 JSON 交给：

```gdscript
HeadsetBridge.submit_external_classification(payload)
```

示例数据：

```json
{
  "action": "look_left",
  "class_id": 2,
  "confidence": 1.0,
  "capture_start_msec": 120000,
  "capture_end_msec": 120000,
  "result_msec": 120000,
  "event_id": "inputds-42",
  "source": "inputds_bci"
}
```

`action` 是当前接口中唯一具有业务含义的分类字段：

- `rest`：不触发游戏操作。
- `clench`：咬牙。
- `look_left`：左看。
- `look_right`：右看。

建议宿主为每个动作提供唯一的 `event_id`，重试时沿用原 ID。[HeadsetBridge](../scripts/core/headset_bridge.gd) 保留最近 256 个事件 ID，忽略缓存内的重复事件。省略该字段时游戏会生成新 ID，无法识别同一事件的重发。游戏不依赖分类模型内部的编号顺序。

当前 `inputds` 的进程内游戏总线只传递最终的 `ControlSignal`，并未把 `BciController` 内部计算出的真实置信度继续传给 Godot。示例中的 `confidence: 1.0` 是 Android 桥为了兼容协议写入的占位值，游戏不会把它显示成“100%”。以后如果宿主总线增加真实置信度，该字段可以继续沿用，无需更改动作名称协议。

## 连续识别

宿主可在任意时间发送动作，无需对齐固定的 1.2 秒时钟。成长法阵、暂停菜单和游戏设置页收到动作时使用相同的导航规则。

## 生命周期

- `InputDsGameBridge` 只在 Godot 游戏 Activity 位于前台时接收动作。
- 游戏退出或进入后台时，桥会从进程内动作总线注销。
- Godot 可调用 host plugin 的 `exitToHost()` 结束游戏 Activity 并返回 `inputds` 主界面。
- 电脑端没有 host plugin 时，触摸测试按钮和 `Q`、`E`、`Space` 仍然可用。
