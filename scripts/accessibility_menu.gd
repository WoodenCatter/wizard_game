class_name GrayboxAccessibilityMenu
extends Control

signal menu_closed
signal headset_device_requested

const BCI_PHASE_INDICATOR_SCRIPT := preload("res://scripts/bci_phase_indicator.gd")

const OPTIONS := [
	&"bci_mode",
	&"handedness",
	&"joystick_scale",
	&"joystick_deadzone",
	&"headset_device",
	&"show_test_buttons",
	&"reduce_flashing",
	&"min_confidence",
	&"music_volume",
	&"sfx_volume",
	&"back",
]

var _selected_index := 0
var _counter_label: Label
var _title_label: Label
var _value_label: Label
var _description_label: Label
var _confirm_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	GameState.settings_changed.connect(_refresh)
	HeadsetBridge.connection_state_changed.connect(_on_headset_connection_state_changed)
	visible = false


func open_menu(reset_selection: bool = true) -> void:
	if visible:
		return
	if reset_selection:
		_selected_index = 0
	visible = true
	_refresh()


func close_menu() -> void:
	visible = false
	menu_closed.emit()


func navigate(direction: int) -> void:
	if not visible:
		return
	_selected_index = wrapi(_selected_index + direction, 0, OPTIONS.size())
	_refresh()


func confirm_selection() -> void:
	if not visible:
		return
	var option_id: StringName = OPTIONS[_selected_index]
	match option_id:
		&"bci_mode":
			GameState.set_setting(option_id, "simulated" if GameState.get_setting(option_id) == "instant" else "instant")
		&"headset_device":
			headset_device_requested.emit()
		&"handedness":
			GameState.set_setting(option_id, "right" if GameState.get_setting(option_id) == "left" else "left")
		&"joystick_scale":
			GameState.set_setting(option_id, _next_float(float(GameState.get_setting(option_id)), [0.8, 1.0, 1.2, 1.4]))
		&"joystick_deadzone":
			GameState.set_setting(option_id, _next_float(float(GameState.get_setting(option_id)), [0.08, 0.12, 0.18, 0.24]))
		&"show_test_buttons", &"reduce_flashing":
			GameState.set_setting(option_id, not bool(GameState.get_setting(option_id)))
		&"min_confidence":
			GameState.set_setting(option_id, _next_float(float(GameState.get_setting(option_id)), [0.50, 0.60, 0.70, 0.80]))
		&"music_volume", &"sfx_volume":
			GameState.set_setting(option_id, _next_float(float(GameState.get_setting(option_id)), [0.0, 0.25, 0.50, 0.75, 1.0]))
		&"back":
			close_menu()
	_refresh()


func _next_float(current: float, choices: Array) -> float:
	var closest_index := 0
	var closest_distance := INF
	for index in range(choices.size()):
		var distance := absf(float(choices[index]) - current)
		if distance < closest_distance:
			closest_distance = distance
			closest_index = index
	return float(choices[(closest_index + 1) % choices.size()])


func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.055, 0.98)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var heading := _make_label(38)
	heading.text = "无障碍与脑电设置"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(heading, -340.0, 34.0, 340.0, 88.0)

	var phase_indicator := BCI_PHASE_INDICATOR_SCRIPT.new()
	phase_indicator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(phase_indicator, 22.0, 18.0, 134.0, 66.0)
	add_child(phase_indicator)

	_counter_label = _make_label(21)
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_counter_label, -180.0, 88.0, 180.0, 126.0)

	var card := ColorRect.new()
	card.color = Color("#1d2940")
	card.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(card, -360.0, -170.0, 360.0, 150.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)

	_title_label = _make_label(31)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_color_override("font_color", Color("#80e5ff"))
	_title_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_title_label, -330.0, -130.0, 330.0, -78.0)

	_value_label = _make_label(28)
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_value_label, -330.0, -64.0, 330.0, -14.0)

	_description_label = _make_label(21)
	_description_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_description_label, -320.0, 4.0, 320.0, 104.0)

	var hint := _make_label(19)
	hint.text = "设置会立即生效并自动保存。真实耳机接入后仍使用本页的置信度与视觉提示设置。"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_set_offsets(hint, -500.0, -164.0, 500.0, -126.0)
	hint.add_theme_color_override("font_color", Color("#b9c8dc"))

	var previous := _make_button("← 左看 / Q\n上一个", Control.PRESET_BOTTOM_LEFT, Vector4(34.0, -112.0, 214.0, -28.0))
	previous.pressed.connect(func(): navigate(-1))
	var next := _make_button("右看 / E →\n下一个", Control.PRESET_BOTTOM_RIGHT, Vector4(-214.0, -112.0, -34.0, -28.0))
	next.pressed.connect(func(): navigate(1))
	_confirm_button = _make_button("咬牙 / Space\n切换", Control.PRESET_CENTER_BOTTOM, Vector4(-125.0, -112.0, 125.0, -28.0))
	_confirm_button.pressed.connect(confirm_selection)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.add_theme_font_size_override("font_size", 20)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(close_button, -132.0, 24.0, -28.0, 68.0)
	close_button.pressed.connect(close_menu)
	add_child(close_button)


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _make_button(text_value: String, anchor_preset: Control.LayoutPreset, offsets: Vector4) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 21)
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


func _refresh() -> void:
	if not is_node_ready():
		return
	var option_id: StringName = OPTIONS[_selected_index]
	_counter_label.text = "设置 %d / %d" % [_selected_index + 1, OPTIONS.size()]
	_title_label.text = _option_title(option_id)
	_value_label.text = _option_value(option_id)
	_description_label.text = _option_description(option_id)
	var confirm_text := "进入" if option_id == &"headset_device" else ("返回" if option_id == &"back" else "切换")
	_confirm_button.text = "咬牙 / Space\n%s" % confirm_text


func _option_title(option_id: StringName) -> String:
	match option_id:
		&"bci_mode": return "测试输入模式"
		&"headset_device": return "耳机设备与调试"
		&"handedness": return "单手布局"
		&"joystick_scale": return "移动轮盘大小"
		&"joystick_deadzone": return "移动轮盘死区"
		&"show_test_buttons": return "屏幕测试动作按钮"
		&"reduce_flashing": return "减少闪动"
		&"min_confidence": return "识别置信度门槛"
		&"music_volume": return "背景音乐音量"
		&"sfx_volume": return "游戏音效音量"
		&"back": return "返回暂停菜单"
	return ""


func _option_value(option_id: StringName) -> String:
	if option_id == &"headset_device":
		return HeadsetBridge.get_connection_summary()
	var value: Variant = GameState.get_setting(option_id)
	match option_id:
		&"bci_mode": return "立即触发" if value == "instant" else "模拟耳机：0.8秒采集 + 0.4秒分析"
		&"handedness": return "左手使用（轮盘在左）" if value == "left" else "右手使用（轮盘在右）"
		&"joystick_scale": return "%d%%" % int(round(float(value) * 100.0))
		&"joystick_deadzone": return "%d%%" % int(round(float(value) * 100.0))
		&"show_test_buttons": return "显示" if bool(value) else "隐藏"
		&"reduce_flashing": return "开启" if bool(value) else "关闭"
		&"min_confidence": return "%d%%" % int(round(float(value) * 100.0))
		&"music_volume", &"sfx_volume": return "%d%%" % int(round(float(value) * 100.0))
		&"back": return "保存并返回"
	return ""


func _option_description(option_id: StringName) -> String:
	match option_id:
		&"bci_mode": return "默认立即触发方便开发；模拟模式按真实节奏，每1.2秒最多识别一个动作。"
		&"headset_device": return "扫描并连接 Naoyun 耳机；连接成功后可查看双耳采样、丢包和数据流状态。电脑端用于预览页面。"
		&"handedness": return "把移动轮盘放到可用手一侧；测试动作按钮放在另一侧。"
		&"joystick_scale": return "较大的轮盘更容易精确拖动，但会占用更多画面。"
		&"joystick_deadzone": return "死区越大，手指轻微抖动越不容易让角色误移动。"
		&"show_test_buttons": return "仅控制平板上的左看、右看、咬牙测试按钮；键盘测试仍可用。"
		&"reduce_flashing": return "三点节奏提示本身不会闪烁；此选项保留用于减少后续受伤和屏幕特效。"
		&"min_confidence": return "未来真实分类结果低于该数值时会被忽略，避免误触发技能。"
		&"music_volume": return "调整未来加入的BGM音量；游戏暂停时BGM也会暂停。"
		&"sfx_volume": return "调整攻击、受伤、拾取和菜单等音效的统一音量。"
		&"back": return "也可以直接点击右上角关闭。"
	return ""


func _on_headset_connection_state_changed(_state: String, _detail: String) -> void:
	if visible and OPTIONS[_selected_index] == &"headset_device":
		_refresh()
