# Naoyun 耳机接入与服务器边界

## 本次参考的完整输入法项目

参考工程位于 `C:\Users\Lenovo\Desktop\inputds`。本次重点核对了：

- `NaoyunBleManager.kt`：扫描、GATT 连接、三路通知、命令和重连。
- `BleProtocol.kt`、EEG parser/assembler/aligner/ring buffer：协议与双耳数据对齐。
- `BciController.kt`、`ModelInference.kt`：本机 ONNX 推理和动作映射。
- `SignalMonitorScreen.kt`、`CollectionScreen.kt`：设备波形、预处理、采集与训练页面。
- `BrainApiClient.kt`、`SecureCredentialStore.kt`：服务器 API 与 Android Keystore 加密凭据。

没有把任何服务器账号、密码或 API key 写入本游戏工程。

## 实际数据链路

```text
Naoyun 双耳耳机
  └─ BLE 通知：左耳数据、右耳数据、命令响应
       └─ 分片重组 + CRC8 校验 + 24位采样转 μV
            └─ 按 8 位包计数配对左右耳（500 Hz）
                 ├─ 设备状态页：降采样波形、采样数、丢包/缺包诊断
                 └─ 本机预处理 + ONNX 模型
                      └─ rest / 咬牙 / 左看 / 右看
                           └─ HeadsetBridge
                                └─ InputRouter → 游戏
```

耳机没有直接发出“左看”这样的游戏指令。它发送的是双耳电信号，动作是由平板上的模型推理得到的。

## BLE 初始化顺序

1. Android 扫描名称包含 `Naoyun` 的 BLE 外设。
2. 点击设备后创建 GATT 连接并发现服务。
3. 串行启用命令通知、左耳数据通知、右耳数据通知；每一步等待 CCCD 写入回调。
4. 发送 `GET_INFO`，读取电量与佩戴状态。
5. 等待 1.2 秒后发送 `OPEN_DATA`。
6. 收到同一包计数的左右耳数据后才进入 `ready`，避免“蓝牙连上了但脑电流没工作”被误认为成功。
7. 意外断线最多自动重连两次；手动断开不会自动重连。

Android 12 及以上需要 `BLUETOOTH_SCAN` 和 `BLUETOOTH_CONNECT`；Android 11 及以下使用旧蓝牙权限和定位权限，并且系统定位服务必须开启。这是旧版 Android 对 BLE 扫描的系统要求，不表示游戏要读取玩家位置。

## 为什么有服务器

从完整项目源码可确认，服务器负责的是：

- 用设备账号/API key 换取访问令牌；
- 同步本地采集用户和服务器 profile；
- 上传 NPZ 脑电训练集；
- 创建并查询个性化训练任务；
- 下载训练完成的 ONNX 模型；
- 输入法中的部分文本预测接口。

因此服务器不是蓝牙中转站，也不应该成为每局游戏的必需条件。合理的离线策略是：

- 扫描和连接耳机：完全本地；
- EEG 采集、预处理、已有 ONNX 模型推理：完全本地；
- 只有创建/同步用户、上传训练数据、训练或下载新模型时才联网。

提供的 `/monitor` 地址应是给人查看服务状态的网页入口；Android 源码实际把 `https://smu-brain.online` 作为 API 根地址，并访问 `/api/v1/...`。这是根据客户端源码得出的结论，本次没有登录或修改服务器。

## 游戏侧边界

游戏只依赖 `HeadsetBridge`，不直接调用 BLE：

- Android 插件名：`NaoyunBci`。
- 插件只向 Godot 发送连接状态、设备列表、低频诊断快照、推理阶段和最终分类 JSON。
- 原始 500 Hz 双耳数据留在原生层，避免大量跨语言调用拖慢游戏。
- 设备状态页打开时，插件可停止“动作命令投递”，但 BLE 和波形继续运行。
- 最终动作仍需经过置信度过滤、`event_id` 去重，再进入 `InputRouter`。

当前原生 BLE 层已完成并通过 Kotlin 编译；本地 ONNX 分类器及服务器采集/训练页面仍是下一阶段工作。插件中已经为 `classification_received` 与 `round_phase_changed` 预留入口。
