# NaoyunBci Godot Android 插件源码

这是游戏的 Android 原生 BLE 层。当前阶段保留源码，不把 AAR 自动加入 Godot 导出；正式平板打包时再完成构建和导出安装。

已实现：

- Android 6–11 与 Android 12+ 的 BLE 权限分流。
- 仅展示名称包含 `Naoyun` 的设备，15 秒低延迟扫描。
- GATT 连接、服务发现、CMD/左耳/右耳三路通知串行启用。
- `GET_INFO` 后等待 1.2 秒发送 `OPEN_DATA`。
- BLE 分片重组、CRC8/MAXIM 校验、24 位有符号 EEG 转换为 μV。
- 左右耳按 8 位包计数精确配对；缺包时建立新采集 epoch，不把断点两侧数据拼进同一个推理窗口。
- 连接/初始化超时、两次自动重连、诊断 JSON 与降采样波形快照。
- Godot v2 插件接口：扫描、连接、断开、系统蓝牙设置、状态/诊断查询和信号回调。

尚未放进本模块：ONNX 推理、个性化采集/训练以及服务器 API。它们与 BLE 连接分层，不能让服务器故障阻止耳机本地连接。`classification_received` 和 `round_phase_changed` 信号已经预留，下一阶段把本机分类器接到这两个信号即可。

正式构建前：

1. 使用项目同版本的 Godot Android 库（当前为 `4.7.1.stable`）。
2. 在 Android Studio 中打开本目录并运行 `gradlew :plugin:assembleRelease`。
3. 按 Godot v2 Android 插件格式把 AAR 放入 `addons/naoyun_bci/bin/`，安装 Android Build Template，并启用 Gradle Build。
4. 在真机上验证权限、扫描、双耳采样计数和断线重连后，再启用分类命令投递。

任何服务器账号/API key 都不能写入源码、Godot 资源或导出预设；需要时使用 Android Keystore 加密保存。
