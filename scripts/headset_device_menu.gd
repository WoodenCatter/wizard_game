class_name GrayboxHeadsetDeviceMenu
extends Control

signal menu_closed

const BCI_PHASE_INDICATOR_SCRIPT := preload("res://scripts/bci_phase_indicator.gd")
const WAVEFORM_PREVIEW_SCRIPT := preload("res://scripts/eeg_waveform_preview.gd")

var _screen_mode := "scan"
var _selected_index := 0
var _options: Array[Dictionary] = []
var _counter_label: Label
var _state_label: Label
var _detail_label: Label
var _title_label: Label
var _value_label: Label
var _description_label: Label
var _diagnostics_label: Label
var _confirm_button: Button
var _waveform: GrayboxEegWaveformPreview
var _notice := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	HeadsetBridge.connection_state_changed.connect(_on_connection_state_changed)
	HeadsetBridge.scan_results_changed.connect(_on_scan_results_changed)
	HeadsetBridge.diagnostics_changed.connect(_on_diagnostics_changed)
	visible = false


func open_menu() -> void:
	if visible:
		return
	HeadsetBridge.refresh_native_plugin()
	HeadsetBridge.set_native_command_delivery_enabled(false)
	_screen_mode = "status" if HeadsetBridge.connection_state == "ready" else "scan"
	_selected_index = 0
	_notice = ""
	visible = true
	_refresh()


func close_menu() -> void:
	if not visible:
		return
	visible = false
	HeadsetBridge.set_native_command_delivery_enabled(true)
	menu_closed.emit()


func navigate(direction: int) -> void:
	if not visible or _options.is_empty():
		return
	_selected_index = wrapi(_selected_index + direction, 0, _options.size())
	_refresh_option_card()


func confirm_selection() -> void:
	if not visible or _options.is_empty():
		return
	_execute_option(_options[_selected_index])


func _execute_option(option: Dictionary) -> void:
	match String(option.get("action", "")):
		"refresh_plugin":
			HeadsetBridge.refresh_native_plugin()
			_notice = "已重新检测 Android 插件接口。"
		"request_permission":
			HeadsetBridge.request_ble_permissions()
		"start_scan":
			HeadsetBridge.start_device_scan()
		"stop_scan":
			HeadsetBridge.stop_device_scan()
		"connect":
			HeadsetBridge.connect_device(String(option.get("address", "")))
		"disconnect":
			HeadsetBridge.disconnect_device()
		"show_status":
			_screen_mode = "status"
			_selected_index = 0
		"show_scan":
			_screen_mode = "scan"
			_selected_index = 0
		"bluetooth_settings":
			HeadsetBridge.open_bluetooth_settings()
		"training_reserved":
			_notice = "采集与个性化训练入口已保留；服务器模块会在后续阶段单独接入。"
		"back":
			close_menu()
			return
	_refresh()


func _build_options() -> void:
	_options.clear()
	var state := HeadsetBridge.connection_state
	if _screen_mode == "status":
		_options.append(_option("返回设备扫描", "show_scan", "查看扫描页和可连接设备。"))
		if state == "ready":
			_options.append(_option("断开耳机", "disconnect", "停止数据流并释放 GATT 连接。"))
			_options.append(_option("采集与个性化训练", "training_reserved", "原输入法中的服务器采集/训练页面入口已预留。"))
		_options.append(_option("返回脑电设置", "back", "回到无障碍与脑电设置。"))
		return

	if state == "unavailable":
		_options.append(_option("重新检测 Android 接口", "refresh_plugin", "电脑端不会加载 Android BLE 插件，这是正常现象。"))
	elif state == "permission_required":
		_options.append(_option("申请蓝牙权限", "request_permission", "Android 12 及以上需要附近设备权限；旧版本需要定位权限。"))
	else:
		if state == "scanning":
			_options.append(_option("停止扫描", "stop_scan", "停止本轮 15 秒低延迟扫描。"))
		elif state in ["connecting", "initializing"]:
			_options.append(_option("取消连接", "disconnect", "停止本次连接和初始化。"))
		elif state == "ready":
			_options.append(_option("查看设备状态", "show_status", "查看双耳采样计数、包对齐和降采样波形。"))
		else:
			_options.append(_option("开始扫描 Naoyun 耳机", "start_scan", "只显示名称中含 Naoyun 的 BLE 设备。"))
		for device_value in HeadsetBridge.get_scan_results():
			if not device_value is Dictionary:
				continue
			var device: Dictionary = device_value
			var name := String(device.get("name", "Naoyun 设备"))
			var address := String(device.get("address", ""))
			var rssi := int(device.get("rssi", 0))
			var item := _option("连接 %s" % name, "connect", "%s · RSSI %d dBm" % [address, rssi])
			item["address"] = address
			_options.append(item)
		if state in ["error", "idle", "disconnected"]:
			_options.append(_option("打开系统蓝牙设置", "bluetooth_settings", "检查蓝牙是否开启或清除旧配对。"))
	_options.append(_option("返回脑电设置", "back", "回到无障碍与脑电设置。"))
	if _options.is_empty():
		_options.append(_option("返回脑电设置", "back", "回到无障碍与脑电设置。"))
	_selected_index = clampi(_selected_index, 0, _options.size() - 1)


func _option(title: String, action: String, description: String) -> Dictionary:
	return {"title": title, "action": action, "description": description}


func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.075, 0.985)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var heading := _make_label(36)
	heading.text = "Naoyun 耳机设备与调试"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(heading, -370.0, 25.0, 370.0, 76.0)

	var phase_indicator := BCI_PHASE_INDICATOR_SCRIPT.new()
	phase_indicator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(phase_indicator, 22.0, 18.0, 134.0, 66.0)
	add_child(phase_indicator)

	_state_label = _make_label(24)
	_state_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(_state_label, 36.0, 92.0, 600.0, 130.0)
	_state_label.add_theme_color_override("font_color", Color("#80e5ff"))

	_detail_label = _make_label(18)
	_detail_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(_detail_label, 36.0, 130.0, 600.0, 184.0)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.add_theme_color_override("font_color", Color("#c5d2e8"))

	var card := ColorRect.new()
	card.color = Color("#1d2940")
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(card, 36.0, 195.0, 595.0, 486.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)

	_counter_label = _make_label(18)
	_counter_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(_counter_label, 58.0, 210.0, 570.0, 242.0)
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_title_label = _make_label(27)
	_title_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(_title_label, 58.0, 260.0, 570.0, 310.0)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_color_override("font_color", Color("#ffe28a"))

	_value_label = _make_label(19)
	_value_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(_value_label, 58.0, 320.0, 570.0, 356.0)
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value_label.add_theme_color_override("font_color", Color("#8deeff"))

	_description_label = _make_label(19)
	_description_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(_description_label, 62.0, 370.0, 566.0, 458.0)
	_description_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_waveform = WAVEFORM_PREVIEW_SCRIPT.new()
	_waveform.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(_waveform, -650.0, 195.0, -36.0, 486.0)
	add_child(_waveform)

	_diagnostics_label = _make_label(17)
	_diagnostics_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(_diagnostics_label, -650.0, 492.0, -36.0, 558.0)
	_diagnostics_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_diagnostics_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_diagnostics_label.add_theme_color_override("font_color", Color("#b9c8dc"))

	var previous := _make_button("← 左看 / Q\n上一个", Control.PRESET_BOTTOM_LEFT, Vector4(34.0, -106.0, 214.0, -24.0))
	previous.pressed.connect(func(): navigate(-1))
	var next := _make_button("右看 / E →\n下一个", Control.PRESET_BOTTOM_RIGHT, Vector4(-214.0, -106.0, -34.0, -24.0))
	next.pressed.connect(func(): navigate(1))
	_confirm_button = _make_button("咬牙 / Space\n执行", Control.PRESET_CENTER_BOTTOM, Vector4(-125.0, -106.0, 125.0, -24.0))
	_confirm_button.pressed.connect(confirm_selection)

	var close_button := Button.new()
	close_button.text = "返回设置"
	close_button.add_theme_font_size_override("font_size", 19)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(close_button, -150.0, 22.0, -28.0, 66.0)
	close_button.pressed.connect(close_menu)
	add_child(close_button)


func _refresh() -> void:
	if not is_node_ready():
		return
	_build_options()
	_state_label.text = "状态：%s" % HeadsetBridge.get_connection_summary()
	_detail_label.text = _notice if not _notice.is_empty() else HeadsetBridge.connection_detail
	_waveform.set_diagnostics(HeadsetBridge.get_diagnostics())
	_refresh_diagnostics()
	_refresh_option_card()


func _refresh_option_card() -> void:
	if _options.is_empty():
		return
	var option := _options[_selected_index]
	_counter_label.text = "%s · 操作 %d / %d" % ["设备状态" if _screen_mode == "status" else "设备扫描", _selected_index + 1, _options.size()]
	_title_label.text = String(option.get("title", ""))
	_value_label.text = String(option.get("address", ""))
	_description_label.text = String(option.get("description", ""))
	_confirm_button.text = "咬牙 / Space\n%s" % ("连接" if option.get("action") == "connect" else "执行")


func _refresh_diagnostics() -> void:
	var data := HeadsetBridge.get_diagnostics()
	if data.is_empty():
		_diagnostics_label.text = "连接耳机并收到双耳数据后，这里显示 500 Hz 采样与包对齐状态。"
		return
	_diagnostics_label.text = "左/右采样：%d / %d  ·  配对包：%d  ·  丢弃包：%d / %d  ·  缺失包对：%d" % [
		int(data.get("left_samples", 0)), int(data.get("right_samples", 0)),
		int(data.get("matched_packets", 0)), int(data.get("left_dropped_packets", 0)),
		int(data.get("right_dropped_packets", 0)), int(data.get("missing_packet_pairs", 0)),
	]


func _on_connection_state_changed(state: String, _detail: String) -> void:
	if state == "ready":
		_screen_mode = "status"
	elif state in ["disconnected", "error", "unavailable"]:
		_screen_mode = "scan"
	if visible:
		_selected_index = 0
		_refresh()


func _on_scan_results_changed(_devices: Array) -> void:
	if visible and _screen_mode == "scan":
		_refresh()


func _on_diagnostics_changed(value: Dictionary) -> void:
	if visible:
		_waveform.set_diagnostics(value)
		_refresh_diagnostics()


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _make_button(text_value: String, anchor_preset: Control.LayoutPreset, offsets: Vector4) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 20)
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_preset(anchor_preset)
	_set_offsets(button, offsets.x, offsets.y, offsets.z, offsets.w)
	add_child(button)
	return button


func _set_offsets(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom
