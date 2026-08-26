extends Node

## inputds 宿主与游戏之间的稳定动作边界。
## 蓝牙连接、脑电采集和分类模型全部留在宿主应用；游戏只接收语义动作。
signal classification_received(action_name: String, class_id: int, confidence: float, capture_start_msec: int, capture_end_msec: int, result_msec: int, event_id: String, source: String)
signal classification_rejected(action_name: String, confidence: float, reason: String)
signal feedback_changed(text_value: String, kind: String)
signal host_availability_changed(available: bool)

const HOST_PLUGIN_NAME := "InputDsGameBridge"
const HOST_RETRY_INTERVAL := 1.0
const VALID_ACTIONS := ["look_left", "look_right", "clench", "rest"]
const CLASS_IDS := {"rest": 0, "clench": 1, "look_left": 2, "look_right": 3}

var feedback_text := "触摸与键盘测试可用"
var host_available := false

var _host_plugin: Object
var _host_retry_remaining := 0.0
var _event_serial := 0
var _seen_event_ids: Dictionary = {}
var _seen_event_order: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	refresh_host_bridge()


func _process(delta: float) -> void:
	if host_available and _host_plugin != null:
		return
	_host_retry_remaining -= delta
	if _host_retry_remaining <= 0.0:
		_host_retry_remaining = HOST_RETRY_INTERVAL
		refresh_host_bridge()


func refresh_host_bridge() -> bool:
	var was_available := host_available
	host_available = false
	_host_plugin = null
	if not Engine.has_singleton(HOST_PLUGIN_NAME):
		if was_available:
			host_availability_changed.emit(false)
		return false
	_host_plugin = Engine.get_singleton(HOST_PLUGIN_NAME)
	if _host_plugin == null or not _host_plugin.has_signal(&"classification_received"):
		if was_available:
			host_availability_changed.emit(false)
		return false
	var callback := Callable(self, "_on_host_classification_received")
	if not _host_plugin.is_connected(&"classification_received", callback):
		_host_plugin.connect(&"classification_received", callback)
	host_available = true
	if not was_available:
		host_availability_changed.emit(true)
		_set_feedback("输入法脑电接口已连接", "host_ready")
	return true


func submit_test_action(action_name: String, source: String = "test") -> bool:
	var normalized := action_name.strip_edges().to_lower()
	if normalized not in VALID_ACTIONS or normalized == "rest":
		_reject(normalized, 1.0, "未知测试动作")
		return false
	var now := Time.get_ticks_msec()
	_accept_classification(normalized, 1.0, now, now, _next_event_id("test"), source, now)
	return true


## inputds 宿主或自动化测试调用的统一入口。
## 必填：action；可选：class_id/confidence/capture_start_msec/capture_end_msec/
## result_msec/event_id/source。相同 event_id 只处理一次。
func submit_external_classification(payload: Dictionary) -> bool:
	var action_name := String(payload.get("action", "rest")).strip_edges().to_lower()
	var confidence := clampf(float(payload.get("confidence", 1.0)), 0.0, 1.0)
	var event_id := String(payload.get("event_id", _next_event_id("external")))
	if _seen_event_ids.has(event_id):
		_reject(action_name, confidence, "重复事件已忽略")
		return false
	_remember_event_id(event_id)
	if action_name not in VALID_ACTIONS:
		_reject(action_name, confidence, "宿主提交了未知动作名")
		return false
	if confidence < float(GameState.get_setting(&"min_confidence", 0.60)):
		_reject(action_name, confidence, "置信度低于阈值")
		return false
	if action_name == "rest":
		_set_feedback("未识别到动作", "rest")
		return true
	var capture_start := int(payload.get("capture_start_msec", Time.get_ticks_msec()))
	var capture_end := int(payload.get("capture_end_msec", capture_start))
	var result_msec := int(payload.get("result_msec", Time.get_ticks_msec()))
	var source := String(payload.get("source", "inputds_host"))
	var class_id := int(payload.get("class_id", CLASS_IDS.get(action_name, -1)))
	_accept_classification(action_name, confidence, capture_start, capture_end, event_id, source, result_msec, class_id)
	return true


func submit_host_classification_json(payload_json: String) -> bool:
	var json := JSON.new()
	if json.parse(payload_json) != OK:
		_reject("", 0.0, "宿主分类数据格式错误")
		return false
	var parsed: Variant = json.data
	if not parsed is Dictionary:
		_reject("", 0.0, "宿主分类数据格式错误")
		return false
	return submit_external_classification(parsed as Dictionary)


func request_exit_to_host() -> bool:
	if not host_available and not refresh_host_bridge():
		return false
	if _host_plugin == null or not _host_plugin.has_method("exitToHost"):
		return false
	_host_plugin.call("exitToHost")
	return true


func get_input_source_summary() -> String:
	return "输入法脑电接口已连接" if host_available else "触摸与键盘测试"


func _on_host_classification_received(payload_json: String) -> void:
	submit_host_classification_json(payload_json)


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


func _next_event_id(prefix: String) -> String:
	_event_serial += 1
	return "%s-%d-%d" % [prefix, Time.get_ticks_msec(), _event_serial]


func _remember_event_id(event_id: String) -> void:
	_seen_event_ids[event_id] = true
	_seen_event_order.append(event_id)
	while _seen_event_order.size() > 256:
		_seen_event_ids.erase(_seen_event_order.pop_front())


func _action_display_name(action_name: String) -> String:
	match action_name:
		"look_left": return "左看"
		"look_right": return "右看"
		"clench": return "咬牙"
	return "无动作"
