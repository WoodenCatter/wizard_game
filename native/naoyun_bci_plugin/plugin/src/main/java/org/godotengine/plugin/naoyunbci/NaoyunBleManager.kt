package org.godotengine.plugin.naoyunbci

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.pm.PackageManager
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import java.util.UUID

class NaoyunBleManager(
    context: Context,
    private val listener: Listener,
) {
    interface Listener {
        fun onStateChanged(state: State, detail: String)
        fun onScanResultsChanged(devices: List<ScannedDevice>)
        fun onDiagnosticsChanged(snapshot: Diagnostics)
    }

    enum class State(val wireName: String) {
        IDLE("idle"),
        SCANNING("scanning"),
        CONNECTING("connecting"),
        INITIALIZING("initializing"),
        READY("ready"),
        DISCONNECTED("disconnected"),
        PERMISSION_REQUIRED("permission_required"),
        ERROR("error"),
    }

    data class ScannedDevice(
        val name: String,
        val address: String,
        val rssi: Int,
        val device: BluetoothDevice,
    )

    data class Diagnostics(
        val leftSamples: Int,
        val rightSamples: Int,
        val acquisitionEpoch: Long,
        val leftPackets: Long,
        val rightPackets: Long,
        val matchedPackets: Long,
        val exactMatches: Long,
        val resyncMatches: Long,
        val leftDroppedPackets: Long,
        val rightDroppedPackets: Long,
        val pendingLeftPackets: Int,
        val pendingRightPackets: Int,
        val missingPacketPairs: Long,
        val lastLeftCounter: Int?,
        val lastRightCounter: Int?,
        val lastMatchedCounter: Int?,
        val lastPairAgeMs: Long?,
        val waveformLeft: FloatArray,
        val waveformRight: FloatArray,
    )

    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val adapter: BluetoothAdapter? =
        appContext.getSystemService(BluetoothManager::class.java)?.adapter
    private val devices = LinkedHashMap<String, ScannedDevice>()
    private val leftAssembler = EegPacketAssembler()
    private val rightAssembler = EegPacketAssembler()
    private val aligner = EegStereoPacketAligner()
    private val ringBuffer = StereoRingBuffer(seconds = 30)
    private val pipelineLock = Any()

    @Volatile var state: State = State.IDLE
        private set
    @Volatile var detail: String = "未连接"
        private set
    @Volatile var acquisitionEpoch: Long = 0L
        private set

    private var scanCallback: ScanCallback? = null
    private var gatt: BluetoothGatt? = null
    private var currentDevice: BluetoothDevice? = null
    private var setupStep = 0
    private var negotiatedMtu = DEFAULT_ATT_MTU
    private var reconnectAttempts = 0
    private var manualDisconnect = true
    private var lastPairElapsed = 0L
    private var lastDiagnosticsElapsed = 0L
    private var hardwareInfo = ""
    private var rawLeftNotifications = 0L
    private var rawRightNotifications = 0L
    private var rawCommandNotifications = 0L

    private val scanTimeout = Runnable {
        if (state == State.SCANNING) {
            stopScan(updateState = true)
        }
    }
    private val initializationTimeout = Runnable {
        if (state == State.CONNECTING || state == State.INITIALIZING) {
            failCurrentConnection("连接或初始化超时，未收到完整数据流", allowReconnect = true)
        }
    }
    private val dataTimeout = Runnable {
        if (state == State.INITIALIZING) {
            failCurrentConnection("数据流命令已发送，但 8 秒内没有收到双耳数据", allowReconnect = true)
        }
    }

    fun hasPermissions(): Boolean = hasScanPermission() && hasConnectPermission()

    fun hasScanPermission(): Boolean = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        appContext.checkSelfPermission(Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED
    } else {
        appContext.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
    }

    fun hasConnectPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            appContext.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED

    @SuppressLint("MissingPermission")
    fun startScan() {
        if (!hasPermissions()) {
            publishState(State.PERMISSION_REQUIRED, "需要系统蓝牙/附近设备权限")
            return
        }
        val bluetoothAdapter = adapter
        if (bluetoothAdapter == null) {
            publishState(State.ERROR, "本设备没有蓝牙适配器")
            return
        }
        if (!bluetoothAdapter.isEnabled) {
            publishState(State.ERROR, "系统蓝牙尚未开启")
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && !isLegacyLocationEnabled()) {
            publishState(State.ERROR, "Android 11 及以下扫描 BLE 需要开启系统定位服务")
            return
        }
        val scanner = bluetoothAdapter.bluetoothLeScanner
        if (scanner == null) {
            publishState(State.ERROR, "无法取得 BLE 扫描器")
            return
        }

        manualDisconnect = true
        mainHandler.removeCallbacksAndMessages(RECONNECT_TOKEN)
        closeGatt()
        currentDevice = null
        reconnectAttempts = 0
        resetSynchronizedData()
        stopScan(updateState = false)
        devices.clear()
        listener.onScanResultsChanged(emptyList())

        scanCallback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, result: ScanResult) {
                val device = result.device
                val name = result.scanRecord?.deviceName ?: device.name ?: return
                if (!name.contains(BleProtocol.DEVICE_NAME_FILTER, ignoreCase = true)) return
                devices[device.address] = ScannedDevice(name, device.address, result.rssi, device)
                listener.onScanResultsChanged(devices.values.sortedByDescending { it.rssi })
            }

            override fun onScanFailed(errorCode: Int) {
                scanCallback = null
                publishState(State.ERROR, "BLE 扫描失败（code=$errorCode）")
            }
        }
        publishState(State.SCANNING, "正在扫描名称中含 Naoyun 的设备…")
        scanner.startScan(
            null,
            ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(),
            scanCallback,
        )
        mainHandler.postDelayed(scanTimeout, SCAN_TIMEOUT_MS)
    }

    @SuppressLint("MissingPermission")
    fun stopScan(updateState: Boolean = true) {
        mainHandler.removeCallbacks(scanTimeout)
        val callback = scanCallback
        scanCallback = null
        if (callback != null && hasScanPermission()) {
            runCatching { adapter?.bluetoothLeScanner?.stopScan(callback) }
        }
        if (updateState && state == State.SCANNING) {
            publishState(State.IDLE, "扫描已停止；共找到 ${devices.size} 个 Naoyun 设备")
        }
    }

    @SuppressLint("MissingPermission")
    fun connect(address: String) {
        if (!hasPermissions()) {
            publishState(State.PERMISSION_REQUIRED, "连接耳机需要系统蓝牙权限")
            return
        }
        val bluetoothAdapter = adapter
        if (bluetoothAdapter == null || !bluetoothAdapter.isEnabled) {
            publishState(State.ERROR, "系统蓝牙不可用或尚未开启")
            return
        }
        val device = devices[address]?.device ?: runCatching {
            bluetoothAdapter.getRemoteDevice(address)
        }.getOrNull()
        if (device == null) {
            publishState(State.ERROR, "设备地址无效：$address")
            return
        }
        stopScan(updateState = false)
        manualDisconnect = false
        currentDevice = device
        reconnectAttempts = 0
        connectInternal(device)
    }

    @SuppressLint("MissingPermission")
    private fun connectInternal(device: BluetoothDevice) {
        closeGatt()
        resetSynchronizedData()
        setupStep = 0
        negotiatedMtu = DEFAULT_ATT_MTU
        val deviceLabel = runCatching { device.name }.getOrNull() ?: device.address
        val message = if (reconnectAttempts == 0) {
            "正在连接 $deviceLabel…"
        } else {
            "正在重连 $deviceLabel（$reconnectAttempts/$MAX_RECONNECT_ATTEMPTS）…"
        }
        publishState(State.CONNECTING, message)
        mainHandler.removeCallbacks(initializationTimeout)
        mainHandler.postDelayed(initializationTimeout, INITIALIZATION_TIMEOUT_MS)
        gatt = device.connectGatt(appContext, false, gattCallback, BluetoothDevice.TRANSPORT_LE)
    }

    @SuppressLint("MissingPermission")
    fun disconnect() {
        manualDisconnect = true
        stopScan(updateState = false)
        mainHandler.removeCallbacksAndMessages(RECONNECT_TOKEN)
        clearConnectionTimeouts()
        closeGatt()
        currentDevice = null
        reconnectAttempts = 0
        setupStep = 0
        resetSynchronizedData()
        publishState(State.DISCONNECTED, "设备已断开")
    }

    fun diagnostics(maxWaveformPoints: Int = 240): Diagnostics {
        val stats = aligner.stats()
        val recent = ringBuffer.recent(1.0f)
        val leftWaveform = downsample(recent.first, maxWaveformPoints.coerceIn(16, 512))
        val rightWaveform = downsample(recent.second, maxWaveformPoints.coerceIn(16, 512))
        val count = ringBuffer.count()
        val now = SystemClock.elapsedRealtime()
        return Diagnostics(
            leftSamples = count,
            rightSamples = count,
            acquisitionEpoch = acquisitionEpoch,
            leftPackets = stats.leftReceived,
            rightPackets = stats.rightReceived,
            matchedPackets = stats.matches,
            exactMatches = stats.exactMatches,
            resyncMatches = stats.resyncMatches,
            leftDroppedPackets = stats.leftDropped,
            rightDroppedPackets = stats.rightDropped,
            pendingLeftPackets = stats.pendingLeft,
            pendingRightPackets = stats.pendingRight,
            missingPacketPairs = stats.missingPairs,
            lastLeftCounter = stats.lastLeftCounter,
            lastRightCounter = stats.lastRightCounter,
            lastMatchedCounter = stats.lastMatchedCounter,
            lastPairAgeMs = if (lastPairElapsed == 0L) null else now - lastPairElapsed,
            waveformLeft = leftWaveform,
            waveformRight = rightWaveform,
        )
    }

    fun resetSynchronizedData() {
        synchronized(pipelineLock) {
            leftAssembler.reset()
            rightAssembler.reset()
            aligner.reset()
            ringBuffer.reset()
            lastPairElapsed = 0L
            lastDiagnosticsElapsed = 0L
            acquisitionEpoch++
            rawLeftNotifications = 0L
            rawRightNotifications = 0L
            rawCommandNotifications = 0L
        }
        publishDiagnostics(force = true)
    }

    @SuppressLint("MissingPermission")
    private val gattCallback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(callbackGatt: BluetoothGatt, status: Int, newState: Int) {
            if (gatt !== callbackGatt) {
                callbackGatt.close()
                return
            }
            if (status != BluetoothGatt.GATT_SUCCESS) {
                callbackGatt.close()
                if (gatt === callbackGatt) gatt = null
                resetSynchronizedData()
                scheduleReconnectOrFail("GATT 连接错误 $status")
                return
            }
            when (newState) {
                BluetoothProfile.STATE_CONNECTED -> mainHandler.post {
                    if (gatt !== callbackGatt) return@post
                    publishState(State.INITIALIZING, "已连接，正在协商脑电数据包 MTU…")
                    val requestStarted = callbackGatt.requestMtu(REQUESTED_ATT_MTU)
                    Log.d(LOG_TAG, "requestMtu($REQUESTED_ATT_MTU) started=$requestStarted")
                    if (!requestStarted) beginServiceDiscovery(callbackGatt, DEFAULT_ATT_MTU)
                    mainHandler.postDelayed({
                        if (gatt === callbackGatt && setupStep == 0) {
                            Log.w(LOG_TAG, "MTU callback timeout; continuing with MTU=$negotiatedMtu")
                            beginServiceDiscovery(callbackGatt, negotiatedMtu)
                        }
                    }, MTU_NEGOTIATION_TIMEOUT_MS)
                }

                BluetoothProfile.STATE_DISCONNECTED -> {
                    callbackGatt.close()
                    if (gatt === callbackGatt) gatt = null
                    resetSynchronizedData()
                    if (manualDisconnect) {
                        publishState(State.DISCONNECTED, "设备已断开")
                    } else {
                        scheduleReconnectOrFail("耳机连接意外断开")
                    }
                }
            }
        }

        override fun onMtuChanged(callbackGatt: BluetoothGatt, mtu: Int, status: Int) {
            if (gatt !== callbackGatt) return
            negotiatedMtu = if (status == BluetoothGatt.GATT_SUCCESS) mtu else DEFAULT_ATT_MTU
            Log.d(LOG_TAG, "MTU changed status=$status mtu=$mtu effective=$negotiatedMtu")
            mainHandler.post { beginServiceDiscovery(callbackGatt, negotiatedMtu) }
        }

        override fun onServicesDiscovered(callbackGatt: BluetoothGatt, status: Int) {
            if (gatt !== callbackGatt) return
            if (status != BluetoothGatt.GATT_SUCCESS) {
                failCurrentConnection("GATT 服务发现失败（$status）", allowReconnect = true)
                return
            }
            Log.d(LOG_TAG, "services discovered count=${callbackGatt.services.size} mtu=$negotiatedMtu")
            setupStep = 1
            if (!enableNotification(callbackGatt, BleProtocol.CMD_NOTIFY_UUID)) {
                failCurrentConnection("找不到命令通知特征", allowReconnect = false)
            }
        }

        override fun onDescriptorWrite(
            callbackGatt: BluetoothGatt,
            descriptor: BluetoothGattDescriptor,
            status: Int,
        ) {
            if (gatt !== callbackGatt) return
            Log.d(
                LOG_TAG,
                "CCCD write step=$setupStep status=$status characteristic=${descriptor.characteristic.uuid}",
            )
            if (status != BluetoothGatt.GATT_SUCCESS) {
                failCurrentConnection("启用通知失败（step=$setupStep, GATT=$status）", allowReconnect = true)
                return
            }
            when (setupStep) {
                1 -> {
                    setupStep = 2
                    if (!enableNotification(callbackGatt, BleProtocol.DATA_LEFT_NOTIFY_UUID)) {
                        failCurrentConnection("找不到左耳数据特征", allowReconnect = false)
                    }
                }

                2 -> {
                    setupStep = 3
                    if (!enableNotification(callbackGatt, BleProtocol.DATA_RIGHT_NOTIFY_UUID)) {
                        failCurrentConnection("找不到右耳数据特征", allowReconnect = false)
                    }
                }

                3 -> {
                    setupStep = 4
                    publishState(State.INITIALIZING, "三路通知已启用，正在读取设备信息…")
                    if (!writeCommand(callbackGatt, BleProtocol.GET_INFO_CMD)) {
                        failCurrentConnection("GET_INFO 命令发送失败", allowReconnect = true)
                        return
                    }
                    mainHandler.postDelayed({
                        if (gatt !== callbackGatt || state != State.INITIALIZING) return@postDelayed
                        if (!writeCommand(callbackGatt, BleProtocol.OPEN_DATA_CMD)) {
                            failCurrentConnection("OPEN_DATA 命令发送失败", allowReconnect = true)
                            return@postDelayed
                        }
                        setupStep = 5
                        publishState(State.INITIALIZING, "等待双耳脑电数据流…")
                        mainHandler.removeCallbacks(dataTimeout)
                        mainHandler.postDelayed(dataTimeout, DATA_READY_TIMEOUT_MS)
                    }, OPEN_DATA_DELAY_MS)
                }
            }
        }

        override fun onCharacteristicWrite(
            callbackGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            status: Int,
        ) {
            if (gatt !== callbackGatt) return
            Log.d(LOG_TAG, "command write callback status=$status uuid=${characteristic.uuid}")
        }

        @Deprecated("Used on Android 12 and lower")
        override fun onCharacteristicChanged(
            callbackGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            if (gatt !== callbackGatt) return
            @Suppress("DEPRECATION")
            val value = characteristic.value ?: return
            handleCharacteristic(characteristic.uuid.toString(), value)
        }

        override fun onCharacteristicChanged(
            callbackGatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            if (gatt !== callbackGatt) return
            handleCharacteristic(characteristic.uuid.toString(), value)
        }
    }

    @SuppressLint("MissingPermission")
    private fun beginServiceDiscovery(callbackGatt: BluetoothGatt, mtu: Int) {
        if (gatt !== callbackGatt || setupStep != 0) return
        setupStep = 1
        val payloadBytes = (mtu - ATT_PROTOCOL_OVERHEAD).coerceAtLeast(0)
        publishState(
            State.INITIALIZING,
            "MTU $mtu（单次通知最多 $payloadBytes 字节），正在发现服务…",
        )
        mainHandler.postDelayed({
            if (gatt !== callbackGatt) return@postDelayed
            if (!callbackGatt.discoverServices()) {
                failCurrentConnection("无法启动 GATT 服务发现", allowReconnect = true)
            }
        }, SERVICE_DISCOVERY_DELAY_MS)
    }

    private fun handleCharacteristic(uuid: String, value: ByteArray) {
        val normalizedUuid = uuid.lowercase()
        val rawIndex = when (normalizedUuid) {
            BleProtocol.DATA_LEFT_NOTIFY_UUID -> ++rawLeftNotifications
            BleProtocol.DATA_RIGHT_NOTIFY_UUID -> ++rawRightNotifications
            BleProtocol.CMD_NOTIFY_UUID -> ++rawCommandNotifications
            else -> 0L
        }
        if (rawIndex == 1L || normalizedUuid == BleProtocol.CMD_NOTIFY_UUID) {
            Log.d(
                LOG_TAG,
                "notify index=$rawIndex uuid=${normalizedUuid.take(8)} len=${value.size}",
            )
        }
        when (normalizedUuid) {
            BleProtocol.DATA_LEFT_NOTIFY_UUID -> appendData(value, EegPacket.Side.LEFT)
            BleProtocol.DATA_RIGHT_NOTIFY_UUID -> appendData(value, EegPacket.Side.RIGHT)
            BleProtocol.CMD_NOTIFY_UUID -> handleCommandResponse(value)
        }
    }

    private fun appendData(value: ByteArray, side: EegPacket.Side) {
        synchronized(pipelineLock) {
            val assembler = if (side == EegPacket.Side.LEFT) leftAssembler else rightAssembler
            assembler.append(value).forEach { packetBytes ->
                val packet = EegDataParser.parse(packetBytes, side) ?: run {
                    Log.w(LOG_TAG, "parser rejected side=$side len=${packetBytes.size}")
                    return@forEach
                }
                val stereo = aligner.append(packet) ?: return@forEach
                if (stereo.missingPairs > 0) acquisitionEpoch++
                ringBuffer.push(stereo.left, stereo.right)
                lastPairElapsed = SystemClock.elapsedRealtime()
                if (state != State.READY) {
                    clearConnectionTimeouts()
                    reconnectAttempts = 0
                    val suffix = if (hardwareInfo.isBlank()) "" else " · $hardwareInfo"
                    publishState(State.READY, "脑电数据流已就绪$suffix")
                }
            }
        }
        publishDiagnostics(force = false)
    }

    private fun handleCommandResponse(data: ByteArray) {
        parseDeviceInfo(data)?.let { hardwareInfo = it }
    }

    private fun parseDeviceInfo(data: ByteArray): String? {
        if (data.size < 16 || !BleProtocol.isHeader(data, 0)) return null
        val command = ((data[2].toInt() and 0xff) shl 8) or (data[3].toInt() and 0xff)
        if (command != 0x00e0) return null
        val wearLeft = if ((data[8].toInt() and 0xff) == 1) "✓" else "✗"
        val wearRight = if ((data[9].toInt() and 0xff) == 1) "✓" else "✗"
        return "电量 L:${data[6].toInt() and 0xff}% R:${data[7].toInt() and 0xff}%" +
            " · 佩戴 L:$wearLeft R:$wearRight"
    }

    @SuppressLint("MissingPermission")
    private fun enableNotification(callbackGatt: BluetoothGatt, uuidText: String): Boolean {
        val characteristic = findCharacteristic(callbackGatt, uuidText) ?: return false
        if (!callbackGatt.setCharacteristicNotification(characteristic, true)) return false
        val cccd = characteristic.getDescriptor(CCCD_UUID) ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            callbackGatt.writeDescriptor(cccd, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE) ==
                BluetoothGatt.GATT_SUCCESS
        } else {
            @Suppress("DEPRECATION")
            cccd.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
            @Suppress("DEPRECATION")
            callbackGatt.writeDescriptor(cccd)
        }
    }

    private fun findCharacteristic(
        callbackGatt: BluetoothGatt,
        uuidText: String,
    ): BluetoothGattCharacteristic? {
        val uuid = UUID.fromString(uuidText)
        callbackGatt.getService(UUID.fromString(BleProtocol.CMD_SERVICE_UUID))
            ?.getCharacteristic(uuid)?.let { return it }
        callbackGatt.getService(UUID.fromString(BleProtocol.DATA_SERVICE_UUID))
            ?.getCharacteristic(uuid)?.let { return it }
        callbackGatt.services.forEach { service ->
            service.getCharacteristic(uuid)?.let { return it }
        }
        return null
    }

    @SuppressLint("MissingPermission")
    private fun writeCommand(callbackGatt: BluetoothGatt, command: ByteArray): Boolean {
        val characteristic = findCharacteristic(callbackGatt, BleProtocol.CMD_WRITE_UUID) ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            callbackGatt.writeCharacteristic(
                characteristic,
                command,
                BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT,
            ) == BluetoothGatt.GATT_SUCCESS
        } else {
            @Suppress("DEPRECATION")
            characteristic.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
            @Suppress("DEPRECATION")
            characteristic.value = command
            @Suppress("DEPRECATION")
            callbackGatt.writeCharacteristic(characteristic)
        }
    }

    private fun publishDiagnostics(force: Boolean) {
        val now = SystemClock.elapsedRealtime()
        if (!force && now - lastDiagnosticsElapsed < DIAGNOSTICS_INTERVAL_MS) return
        lastDiagnosticsElapsed = now
        listener.onDiagnosticsChanged(diagnostics())
    }

    private fun publishState(next: State, message: String) {
        state = next
        detail = message
        if (Looper.myLooper() == Looper.getMainLooper()) {
            listener.onStateChanged(next, message)
        } else {
            mainHandler.post { listener.onStateChanged(next, message) }
        }
    }

    private fun failCurrentConnection(message: String, allowReconnect: Boolean) {
        clearConnectionTimeouts()
        closeGatt()
        resetSynchronizedData()
        if (allowReconnect && !manualDisconnect) {
            scheduleReconnectOrFail(message)
        } else {
            publishState(State.ERROR, message)
        }
    }

    private fun scheduleReconnectOrFail(reason: String) {
        val device = currentDevice
        if (!manualDisconnect && device != null && reconnectAttempts < MAX_RECONNECT_ATTEMPTS) {
            reconnectAttempts++
            publishState(
                State.CONNECTING,
                "$reason；${RECONNECT_DELAY_MS}ms 后进行第 $reconnectAttempts 次重连",
            )
            mainHandler.postAtTime(
                { if (!manualDisconnect && currentDevice == device) connectInternal(device) },
                RECONNECT_TOKEN,
                SystemClock.uptimeMillis() + RECONNECT_DELAY_MS,
            )
        } else {
            publishState(State.ERROR, "$reason；自动重连已停止")
        }
    }

    @SuppressLint("MissingPermission")
    private fun closeGatt() {
        val current = gatt
        gatt = null
        if (current != null) {
            runCatching { current.disconnect() }
            runCatching { current.close() }
        }
    }

    private fun clearConnectionTimeouts() {
        mainHandler.removeCallbacks(initializationTimeout)
        mainHandler.removeCallbacks(dataTimeout)
    }

    private fun isLegacyLocationEnabled(): Boolean {
        val manager = appContext.getSystemService(LocationManager::class.java) ?: return false
        return manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
            manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
    }

    private fun downsample(values: FloatArray, maxPoints: Int): FloatArray {
        if (values.size <= maxPoints) return values
        val result = FloatArray(maxPoints)
        for (target in 0 until maxPoints) {
            val start = target * values.size / maxPoints
            val end = ((target + 1) * values.size / maxPoints).coerceAtMost(values.size)
            var sum = 0f
            for (source in start until end) sum += values[source]
            result[target] = if (end > start) sum / (end - start) else values[start]
        }
        return result
    }

    private companion object {
        const val LOG_TAG = "NaoyunGameBLE"
        const val DEFAULT_ATT_MTU = 23
        const val REQUESTED_ATT_MTU = 517
        const val ATT_PROTOCOL_OVERHEAD = 3
        // Huawei tablets may report a successful MTU change more than two seconds
        // after requestMtu(). Starting service discovery while that GATT operation
        // is still active can silently prevent onServicesDiscovered from arriving.
        const val MTU_NEGOTIATION_TIMEOUT_MS = 5_000L
        const val SCAN_TIMEOUT_MS = 15_000L
        const val SERVICE_DISCOVERY_DELAY_MS = 300L
        const val OPEN_DATA_DELAY_MS = 1_200L
        const val INITIALIZATION_TIMEOUT_MS = 15_000L
        const val DATA_READY_TIMEOUT_MS = 8_000L
        const val MAX_RECONNECT_ATTEMPTS = 2
        const val RECONNECT_DELAY_MS = 800L
        const val DIAGNOSTICS_INTERVAL_MS = 250L
        val RECONNECT_TOKEN = Any()
        val CCCD_UUID: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
    }
}
