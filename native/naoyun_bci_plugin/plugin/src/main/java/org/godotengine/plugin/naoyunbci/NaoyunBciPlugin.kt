package org.godotengine.plugin.naoyunbci

import android.Manifest
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray
import org.json.JSONObject

open class NaoyunBciPluginBase(godot: Godot) : GodotPlugin(godot), NaoyunBleManager.Listener {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var bleManager: NaoyunBleManager? = null
    private var currentState = NaoyunBleManager.State.IDLE.wireName
    private var currentDetail = "未连接"
    private var scanResultsJson = "[]"
    private var diagnosticsJson = "{}"
    private var commandDeliveryEnabled = true

    override fun getPluginName(): String = PLUGIN_NAME

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("connection_state_changed", String::class.java, String::class.java),
        SignalInfo("scan_results_changed", String::class.java),
        SignalInfo("diagnostics_changed", String::class.java),
        SignalInfo("classification_received", String::class.java),
        SignalInfo(
            "round_phase_changed",
            String::class.java,
            Int::class.javaObjectType,
            Float::class.javaObjectType,
        ),
    )

    @UsedByGodot
    open fun hasBlePermissions(): Boolean = manager()?.hasPermissions() == true

    @UsedByGodot
    open fun requestBlePermissions() {
        val host = activity ?: return
        val permissions = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        host.runOnUiThread {
            host.requestPermissions(permissions, BLE_PERMISSION_REQUEST_CODE)
        }
    }

    @UsedByGodot
    open fun startScan() {
        manager()?.startScan() ?: publishUnavailable()
    }

    @UsedByGodot
    open fun stopScan() {
        manager()?.stopScan(updateState = true)
    }

    @UsedByGodot
    open fun connectDevice(address: String) {
        manager()?.connect(address) ?: publishUnavailable()
    }

    @UsedByGodot
    open fun disconnectDevice() {
        manager()?.disconnect()
    }

    @UsedByGodot
    open fun openBluetoothSettings() {
        val host = activity ?: return
        host.runOnUiThread {
            host.startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
        }
    }

    @UsedByGodot
    open fun getState(): String = currentState

    @UsedByGodot
    open fun getDeviceInfo(): String = currentDetail

    @UsedByGodot
    open fun getScanResultsJson(): String = scanResultsJson

    @UsedByGodot
    open fun getDiagnosticsJson(): String = diagnosticsJson

    /**
     * BLE is production-shaped, but the ONNX classifier is deliberately a
     * separate module. This stays false until that classifier is attached.
     */
    @UsedByGodot
    open fun isCommandPipelineReady(): Boolean = false

    @UsedByGodot
    open fun setCommandDeliveryEnabled(enabled: Boolean) {
        commandDeliveryEnabled = enabled
    }

    override fun onStateChanged(state: NaoyunBleManager.State, detail: String) {
        currentState = state.wireName
        currentDetail = detail
        safeEmit("connection_state_changed", currentState, currentDetail)
    }

    override fun onScanResultsChanged(devices: List<NaoyunBleManager.ScannedDevice>) {
        scanResultsJson = JSONArray().apply {
            devices.forEach { device ->
                put(JSONObject().apply {
                    put("name", device.name)
                    put("address", device.address)
                    put("rssi", device.rssi)
                })
            }
        }.toString()
        safeEmit("scan_results_changed", scanResultsJson)
    }

    override fun onDiagnosticsChanged(snapshot: NaoyunBleManager.Diagnostics) {
        diagnosticsJson = JSONObject().apply {
            put("left_samples", snapshot.leftSamples)
            put("right_samples", snapshot.rightSamples)
            put("acquisition_epoch", snapshot.acquisitionEpoch)
            put("left_packets", snapshot.leftPackets)
            put("right_packets", snapshot.rightPackets)
            put("matched_packets", snapshot.matchedPackets)
            put("exact_matches", snapshot.exactMatches)
            put("resync_matches", snapshot.resyncMatches)
            put("left_dropped_packets", snapshot.leftDroppedPackets)
            put("right_dropped_packets", snapshot.rightDroppedPackets)
            put("pending_left_packets", snapshot.pendingLeftPackets)
            put("pending_right_packets", snapshot.pendingRightPackets)
            put("missing_packet_pairs", snapshot.missingPacketPairs)
            put("last_left_counter", snapshot.lastLeftCounter ?: JSONObject.NULL)
            put("last_right_counter", snapshot.lastRightCounter ?: JSONObject.NULL)
            put("last_matched_counter", snapshot.lastMatchedCounter ?: JSONObject.NULL)
            put("last_pair_age_ms", snapshot.lastPairAgeMs ?: JSONObject.NULL)
            put("waveform_range_uv", 200.0)
            put("waveform_left", snapshot.waveformLeft.toJson())
            put("waveform_right", snapshot.waveformRight.toJson())
        }.toString()
        safeEmit("diagnostics_changed", diagnosticsJson)
    }

    /** Entry point reserved for the local ONNX classifier module. */
    internal fun publishClassification(
        action: String,
        classId: Int,
        confidence: Float,
        captureStartMs: Long,
        captureEndMs: Long,
        resultMs: Long,
        eventId: String,
    ) {
        if (!commandDeliveryEnabled) return
        val payload = JSONObject().apply {
            put("action", action)
            put("class_id", classId)
            put("confidence", confidence.toDouble())
            put("capture_start_msec", captureStartMs)
            put("capture_end_msec", captureEndMs)
            put("result_msec", resultMs)
            put("event_id", eventId)
            put("source", "naoyun_android_plugin")
        }.toString()
        safeEmit("classification_received", payload)
    }

    /** Entry point reserved for the 0.8 s capture + 0.4 s analysis scheduler. */
    internal fun publishRoundPhase(phase: String, roundId: Int, durationSeconds: Float) {
        safeEmit("round_phase_changed", phase, roundId, durationSeconds)
    }

    private fun manager(): NaoyunBleManager? {
        bleManager?.let { return it }
        val host = activity ?: return null
        return NaoyunBleManager(host.applicationContext, this).also { bleManager = it }
    }

    private fun publishUnavailable() {
        currentState = NaoyunBleManager.State.ERROR.wireName
        currentDetail = "Godot Android Activity 尚未就绪"
        safeEmit("connection_state_changed", currentState, currentDetail)
    }

    private fun safeEmit(signal: String, vararg arguments: Any) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            emitSignal(signal, *arguments)
        } else {
            mainHandler.post { emitSignal(signal, *arguments) }
        }
    }

    private fun FloatArray.toJson(): JSONArray = JSONArray().also { array ->
        forEach { array.put(it.toDouble()) }
    }

    private companion object {
        const val PLUGIN_NAME = "NaoyunBci"
        const val BLE_PERMISSION_REQUEST_CODE = 27041
    }
}
