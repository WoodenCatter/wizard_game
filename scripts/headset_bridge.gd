extends Node

## 耳机/分类器与游戏之间的稳定边界。
## Android 插件以后只需调用 submit_external_classification(payload)，游戏层无需改动。
signal connection_state_changed(state: String, detail: String)
signal round_phase_changed(phase: String, round_id: int, phase_duration: float)
signal classification_received(action_name: String, class_id: int, confidence: float, capture_start_msec: int, capture_end_msec: int, result_msec: int, event_id: String, source: String)
signal classification_rejected(action_name: String, confidence: float, reason: String)
signal feedback_changed(text_value: String, kind: String)
signal cue_index_changed(index: int)
signal native_plugin_availability_changed(available: bool)
signal scan_results_changed(devices: Array)
signal diagnostics_changed(diagnostics: Dictionary)

const CAPTURE_DURATION := 0.8
const ANALYZE_DURATION := 0.4
const CUE_INTERVAL := 1.2
const VALID_ACTIONS := ["look_left", "look_right", "clench", "rest"]
const CLASS_IDS := {"rest": 0, "clench": 1, "look_left": 2, "look_right": 3}
const NATIVE_PLUGIN_NAME := "NaoyunBci"
const NATIVE_POLL_INTERVAL := 0.5
const NATIVE_RETRY_INTERVAL := 1.0

var phase := "idle"
var phase_remaining := 0.0
var round_id := 0
var feedback_text := "测试输入：立即触发"
var external_source_active := false
var cue_index := 0
var native_plugin_available := false
var connection_state := "unavailable"
var connection_detail := "Android 耳机插件尚未安装；电脑端只能预览设备页面"
var scan_results: Array = []
var diagnostics: Dictionary = {}

var _pending_action := ""
var _pending_source := ""
var _capture_start_msec := 0
var _event_serial := 0
var _seen_event_ids: Dictionary = {}
var _seen_event_order: Array[String] = []
var _cue_remaining := CUE_INTERVAL
var _last_external_cue_round := -1
var _native_plugin: Object
var _native_poll_remaining := 0.0
var _native_retry_remaining := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.settings_changed.connect(_on_settings_changed)
	_on_settings_changed()
	refresh_native_plugin()


func _process(delta: float) -> void:
	_retry_native_plugin(delta)
	_poll_native_plugin(delta)
	if external_source_active:
		phase_remaining = maxf(0.0, phase_remaining - delta)
		return
	_update_cue_clock(delta)
	if String(GameState.get_setting(&"bci_mode", "instant")) != "simulated":
		return
	phase_remaining -= delta
	while phase_remaining <= 0.0:
		var overflow := -phase_remaining
		if phase == "capture":
			_start_analyze_phase()
		else:
			_finish_mock_round()
			_start_capture_phase()
		phase_remaining -= overflow


func submit_test_action(action_name: String, source: String = "test") -> bool:
	var normalized := action_name.strip_edges().to_lower()
	if normalized not in VALID_ACTIONS or normalized == "rest":
		_reject(normalized, 1.0, "未知测试动作")
		return false
	if String(GameState.get_setting(&"bci_mode", "instant")) == "instant":
		_accept_classification(normalized, 1.0, Time.get_ticks_msec(), Time.get_ticks_msec(), _next_event_id("instant"), source)
		return true
	if phase != "capture":
		_reject(normalized, 1.0, "正在分析，请等待下一个亮黄色光点")
		return false
	if not _pending_action.is_empty():
		_reject(normalized, 1.0, "本轮已经记录过一个动作")
		return false
	_pending_action = normalized
	_pending_source = source
	_set_feedback("已记录%s，等待分析" % _action_display_name(normalized), "captured")
	return true


## 未来 Godot Android 插件调用的入口。payload 使用明确动作名，不依赖类别编号顺序。
## 必填：action；可选：class_id/confidence/capture_start_msec/capture_end_msec/
## result_msec/event_id/source。相同 event_id 只会处理一次。
func submit_external_classification(payload: Dictionary) -> bool:
	var action_name := String(payload.get("action", "rest")).strip_edges().to_lower()
	var confidence := clampf(float(payload.get("confidence", 0.0)), 0.0, 1.0)
	var event_id := String(payload.get("event_id", _next_event_id("external")))
	if _seen_event_ids.has(event_id):
		_reject(action_name, confidence, "重复事件已忽略")
		return false
	_remember_event_id(event_id)
	if action_name not in VALID_ACTIONS:
		_reject(action_name, confidence, "插件提交了未知动作名")
		return false
	if confidence < float(GameState.get_setting(&"min_confidence", 0.60)):
		_reject(action_name, confidence, "置信度低于阈值")
		return false
	if action_name == "rest":
		_set_feedback("本轮未识别到动作", "rest")
		return true
	var capture_start := int(payload.get("capture_start_msec", Time.get_ticks_msec()))
	var capture_end := int(payload.get("capture_end_msec", capture_start))
	var result_msec := int(payload.get("result_msec", Time.get_ticks_msec()))
	var source := String(payload.get("source", "android_plugin"))
	_accept_classification(action_name, confidence, capture_start, capture_end, event_id, source, result_msec, int(payload.get("class_id", CLASS_IDS[action_name])))
	return true


## 真实 Android 插件连接后调用。启用时停止内置1.2秒模拟时钟，阶段由插件通知。
func set_external_source_active(active: bool) -> void:
	external_source_active = active
	if active:
		phase = "idle"
		phase_remaining = 0.0
		round_phase_changed.emit(phase, round_id, 0.0)
	else:
		_on_settings_changed()


func update_connection_state(state: String, detail: String = "") -> void:
	connection_state = state.strip_edges().to_lower()
	connection_detail = detail
	connection_state_changed.emit(connection_state, connection_detail)


func refresh_native_plugin() -> bool:
	var singleton_names := Engine.get_singleton_list()
	var has_native_singleton := Engine.has_singleton(NATIVE_PLUGIN_NAME)
	print("[HeadsetBridge] Android=%s; has %s=%s; singleton_count=%d" % [
		OS.get_name() == "Android",
		NATIVE_PLUGIN_NAME,
		has_native_singleton,
		singleton_names.size(),
	])
	if not has_native_singleton:
		if OS.get_name() == "Android":
			print("[HeadsetBridge] Android singleton list: %s" % [singleton_names])
		_native_plugin = null
		var became_unavailable := native_plugin_available
		native_plugin_available = false
		if became_unavailable:
			native_plugin_availability_changed.emit(false)
		update_connection_state("unavailable", "Android 耳机插件尚未安装；电脑端只能预览设备页面")
		return false
	_native_plugin = Engine.get_singleton(NATIVE_PLUGIN_NAME)
	if _native_plugin == null:
		native_plugin_available = false
		update_connection_state("error", "找到了插件名称，但无法取得插件实例")
		return false
	print("[HeadsetBridge] Native state probe: %s" % [String(_native_plugin.call("getState"))])
	var became_available := not native_plugin_available
	native_plugin_available = true
	if became_available:
		native_plugin_availability_changed.emit(true)
	_connect_native_signal(&"connection_state_changed", _on_native_connection_state_changed)
	_connect_native_signal(&"scan_results_changed", _on_native_scan_results_changed)
	_connect_native_signal(&"diagnostics_changed", _on_native_diagnostics_changed)
	_connect_native_signal(&"classification_received", _on_native_classification_received)
	_connect_native_signal(&"round_phase_changed", _on_native_round_phase_changed)
	_sync_native_snapshot()
	return true


func get_connection_summary() -> String:
	match connection_state:
		"ready": return "已连接 · 脑电数据流就绪"
		"scanning": return "正在扫描 Naoyun 设备"
		"connecting": return "正在连接耳机"
		"initializing": return "已连接，正在初始化数据流"
		"permission_required": return "需要蓝牙权限"
		"error": return "连接异常"
		"idle", "disconnected": return "未连接"
		"unavailable": return "电脑预览 / Android 插件未安装"
	return connection_state


func get_scan_results() -> Array:
	return scan_results.duplicate(true)


func get_diagnostics() -> Dictionary:
	return diagnostics.duplicate(true)


func request_ble_permissions() -> bool:
	if not _ensure_native_plugin():
		return false
	_native_plugin.call("requestBlePermissions")
	update_connection_state("permission_required", "已请求系统蓝牙权限；授权后请再次开始扫描")
	return true


func start_device_scan() -> bool:
	if not _ensure_native_plugin():
		return false
	if not bool(_native_plugin.call("hasBlePermissions")):
		request_ble_permissions()
		return false
	_native_plugin.call("startScan")
	return true


func stop_device_scan() -> bool:
	if not _ensure_native_plugin():
		return false
	_native_plugin.call("stopScan")
	return true


func connect_device(address: String) -> bool:
	if not _ensure_native_plugin() or address.strip_edges().is_empty():
		return false
	_native_plugin.call("connectDevice", address.strip_edges())
	return true


func disconnect_device() -> bool:
	if not _ensure_native_plugin():
		return false
	_native_plugin.call("disconnectDevice")
	return true


func open_bluetooth_settings() -> bool:
	if not _ensure_native_plugin():
		return false
	_native_plugin.call("openBluetoothSettings")
	return true


func set_native_command_delivery_enabled(enabled: bool) -> void:
	if _native_plugin != null:
		_native_plugin.call("setCommandDeliveryEnabled", enabled)


func submit_native_classification_json(payload_json: String) -> bool:
	var parser := JSON.new()
	if parser.parse(payload_json) != OK:
		_reject("", 0.0, "Android 插件提交了无效的分类 JSON")
		return false
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		_reject("", 0.0, "Android 插件提交了无效的分类 JSON")
		return false
	return submit_external_classification(parsed as Dictionary)


func _ensure_native_plugin() -> bool:
	return native_plugin_available or refresh_native_plugin()


func _connect_native_signal(signal_name: StringName, callback: Callable) -> void:
	if _native_plugin.has_signal(signal_name) and not _native_plugin.is_connected(signal_name, callback):
		_native_plugin.connect(signal_name, callback)


func _poll_native_plugin(delta: float) -> void:
	if not native_plugin_available or _native_plugin == null:
		return
	_native_poll_remaining -= delta
	if _native_poll_remaining > 0.0:
		return
	_native_poll_remaining = NATIVE_POLL_INTERVAL
	_sync_native_snapshot()


func _retry_native_plugin(delta: float) -> void:
	if native_plugin_available and _native_plugin != null:
		return
	_native_retry_remaining -= delta
	if _native_retry_remaining > 0.0:
		return
	_native_retry_remaining = NATIVE_RETRY_INTERVAL
	refresh_native_plugin()


func _sync_native_snapshot() -> void:
	if _native_plugin == null:
		return
	var native_state := String(_native_plugin.call("getState"))
	var native_detail := String(_native_plugin.call("getDeviceInfo"))
	if native_state != connection_state or native_detail != connection_detail:
		_on_native_connection_state_changed(native_state, native_detail)
	_on_native_scan_results_changed(String(_native_plugin.call("getScanResultsJson")))
	_on_native_diagnostics_changed(String(_native_plugin.call("getDiagnosticsJson")))


func _on_native_connection_state_changed(state: String, detail: String) -> void:
	update_connection_state(state, detail)
	var pipeline_ready := false
	if connection_state == "ready" and _native_plugin != null:
		pipeline_ready = bool(_native_plugin.call("isCommandPipelineReady"))
	set_external_source_active(pipeline_ready)


func _on_native_scan_results_changed(payload_json: String) -> void:
	var parsed: Variant = JSON.parse_string(payload_json)
	if not parsed is Array:
		return
	var next_results: Array = parsed
	if next_results == scan_results:
		return
	scan_results = next_results
	scan_results_changed.emit(get_scan_results())


func _on_native_diagnostics_changed(payload_json: String) -> void:
	var parsed: Variant = JSON.parse_string(payload_json)
	if not parsed is Dictionary:
		return
	var next_diagnostics: Dictionary = parsed
	if next_diagnostics == diagnostics:
		return
	diagnostics = next_diagnostics
	diagnostics_changed.emit(get_diagnostics())


func _on_native_classification_received(payload_json: String) -> void:
	submit_native_classification_json(payload_json)


func _on_native_round_phase_changed(new_phase: String, external_round_id: int, duration: float) -> void:
	notify_external_round_phase(new_phase, external_round_id, duration)


## 让游戏的三点节奏提示与耳机真实采集窗口同步。phase只接受idle/capture/analyze。
func notify_external_round_phase(new_phase: String, external_round_id: int, duration: float) -> bool:
	if new_phase not in ["idle", "capture", "analyze"]:
		return false
	external_source_active = true
	phase = new_phase
	round_id = external_round_id
	phase_remaining = maxf(0.0, duration)
	if phase == "capture" and external_round_id != _last_external_cue_round:
		_last_external_cue_round = external_round_id
		_advance_cue()
	round_phase_changed.emit(phase, round_id, phase_remaining)
	return true


func _on_settings_changed() -> void:
	if external_source_active:
		return
	if String(GameState.get_setting(&"bci_mode", "instant")) == "simulated":
		_start_capture_phase()
	else:
		phase = "idle"
		phase_remaining = 0.0
		_pending_action = ""
		_pending_source = ""
		_set_feedback("测试输入：立即触发", "idle")
		round_phase_changed.emit(phase, round_id, 0.0)


func _start_capture_phase() -> void:
	round_id += 1
	phase = "capture"
	phase_remaining = CAPTURE_DURATION
	_capture_start_msec = Time.get_ticks_msec()
	_pending_action = ""
	_pending_source = ""
	_set_feedback("本轮正在采集动作（0.8秒）", "capture")
	round_phase_changed.emit(phase, round_id, CAPTURE_DURATION)


func _start_analyze_phase() -> void:
	phase = "analyze"
	phase_remaining = ANALYZE_DURATION
	_set_feedback("本轮正在分析（0.4秒）", "analyze")
	round_phase_changed.emit(phase, round_id, ANALYZE_DURATION)


func _finish_mock_round() -> void:
	if _pending_action.is_empty():
		_set_feedback("本轮未识别到动作", "rest")
		return
	var action_name := _pending_action
	var source := _pending_source
	_accept_classification(action_name, 0.95, _capture_start_msec, _capture_start_msec + 800, _next_event_id("mock"), source)


func _accept_classification(action_name: String, confidence: float, capture_start: int, capture_end: int, event_id: String, source: String, result_msec: int = -1, class_id: int = -1) -> void:
	var final_result_msec := Time.get_ticks_msec() if result_msec < 0 else result_msec
	var final_class_id := int(CLASS_IDS.get(action_name, -1)) if class_id < 0 else class_id
	classification_received.emit(action_name, final_class_id, confidence, capture_start, capture_end, final_result_msec, event_id, source)
	InputRouter.submit_classified_action(action_name, source, capture_end, confidence)
	_set_feedback("识别：%s（%d%%）" % [_action_display_name(action_name), int(round(confidence * 100.0))], "accepted")


func _reject(action_name: String, confidence: float, reason: String) -> void:
	classification_rejected.emit(action_name, confidence, reason)
	_set_feedback(reason, "rejected")


func _set_feedback(text_value: String, kind: String) -> void:
	feedback_text = text_value
	feedback_changed.emit(text_value, kind)


func _update_cue_clock(delta: float) -> void:
	_cue_remaining -= delta
	while _cue_remaining <= 0.0:
		_cue_remaining += CUE_INTERVAL
		_advance_cue()


func _advance_cue() -> void:
	cue_index = (cue_index + 1) % 3
	cue_index_changed.emit(cue_index)


func _next_event_id(prefix: String) -> String:
	_event_serial += 1
	return "%s-%d-%d" % [prefix, Time.get_ticks_msec(), _event_serial]


func _remember_event_id(event_id: String) -> void:
	_seen_event_ids[event_id] = true
	_seen_event_order.append(event_id)
	if _seen_event_order.size() > 64:
		_seen_event_ids.erase(_seen_event_order.pop_front())


func _action_display_name(action_name: String) -> String:
	match action_name:
		"look_left": return "左看"
		"look_right": return "右看"
		"clench": return "咬牙"
	return "静息"
