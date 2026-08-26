class_name GrayboxWorkbenchMenu
extends Control

signal menu_closed
signal action_message(text_value: String)

const PARCHMENT_UI_STYLE := preload("res://scripts/ui/parchment_ui_style.gd")

const OPTIONS := [
	&"max_health",
	&"damage_bonus",
	&"move_speed",
	&"crit_chance",
	&"crit_damage",
	&"back",
]

var _selected_index := 0
var _counter_label: Label
var _title_label: Label
var _value_label: Label
var _description_label: Label
var _cost_label: Label
var _feedback_label: Label
var _loadout_label: Label
var _confirm_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	GameState.data_changed.connect(_refresh)
	visible = false


func open_menu() -> void:
	_selected_index = 0
	_feedback_label.text = ""
	visible = true
	_refresh()


func close_menu() -> void:
	visible = false
	menu_closed.emit()


func navigate(direction: int) -> void:
	if not visible:
		return
	_selected_index = wrapi(_selected_index + direction, 0, OPTIONS.size())
	_feedback_label.text = ""
	_refresh()


func confirm_selection() -> void:
	if not visible:
		return
	var option_id: StringName = OPTIONS[_selected_index]
	var result: Dictionary
	match option_id:
		&"back":
			close_menu()
			return
		_:
			result = GameState.purchase_upgrade(option_id)
	if not result.is_empty():
		var message := String(result.get("message", ""))
		_feedback_label.text = message
		PARCHMENT_UI_STYLE.style_label(_feedback_label, &"success" if bool(result.get("success", false)) else &"error")
		action_message.emit(message)
	_refresh()


func _build_ui() -> void:
	PARCHMENT_UI_STYLE.add_menu_background(self)

	var heading := Label.new()
	heading.text = "成长法阵"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 38)
	heading.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(heading, -300.0, 48.0, 300.0, 100.0)
	PARCHMENT_UI_STYLE.style_label(heading, &"title")
	add_child(heading)

	_counter_label = _make_label(22, HORIZONTAL_ALIGNMENT_CENTER)
	_counter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_counter_label, -180.0, 100.0, 180.0, 136.0)
	PARCHMENT_UI_STYLE.style_label(_counter_label, &"muted")

	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(card, -430.0, -170.0, 430.0, 158.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PARCHMENT_UI_STYLE.style_content_panel(card)
	add_child(card)

	_title_label = _make_label(32, HORIZONTAL_ALIGNMENT_CENTER)
	_title_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_title_label, -320.0, -142.0, 320.0, -94.0)
	PARCHMENT_UI_STYLE.style_label(_title_label, &"accent")

	_value_label = _make_label(27, HORIZONTAL_ALIGNMENT_CENTER)
	_value_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_value_label, -320.0, -82.0, 320.0, -35.0)

	_description_label = _make_label(21, HORIZONTAL_ALIGNMENT_CENTER)
	_description_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_description_label, -330.0, -22.0, 330.0, 46.0)
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_cost_label = _make_label(25, HORIZONTAL_ALIGNMENT_CENTER)
	_cost_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_cost_label, -320.0, 64.0, 320.0, 108.0)
	PARCHMENT_UI_STYLE.style_label(_cost_label, &"cost")

	_feedback_label = _make_label(21, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_feedback_label, -330.0, 116.0, 330.0, 154.0)

	_loadout_label = _make_label(21, HORIZONTAL_ALIGNMENT_CENTER)
	_loadout_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_loadout_label, -480.0, 178.0, 480.0, 216.0)
	PARCHMENT_UI_STYLE.style_label(_loadout_label, &"muted")

	var previous := _make_button("← 左看 / Q\n上一个", Control.PRESET_CENTER, Vector4(-420.0, 228.0, -150.0, 300.0))
	previous.pressed.connect(func(): navigate(-1))
	var next := _make_button("右看 / E →\n下一个", Control.PRESET_CENTER, Vector4(150.0, 228.0, 420.0, 300.0))
	next.pressed.connect(func(): navigate(1))
	_confirm_button = _make_button("咬牙 / Space\n确认", Control.PRESET_CENTER, Vector4(-135.0, 228.0, 135.0, 300.0))
	_confirm_button.pressed.connect(confirm_selection)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.add_theme_font_size_override("font_size", 20)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(close_button, -150.0, 42.0, -50.0, 88.0)
	PARCHMENT_UI_STYLE.style_button(close_button)
	close_button.pressed.connect(close_menu)
	add_child(close_button)


func _make_label(font_size: int, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PARCHMENT_UI_STYLE.style_label(label)
	add_child(label)
	return label


func _make_button(text_value: String, anchor_preset: Control.LayoutPreset, offsets: Vector4) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 21)
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_preset(anchor_preset)
	_set_offsets(button, offsets.x, offsets.y, offsets.z, offsets.w)
	PARCHMENT_UI_STYLE.style_button(button)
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
	_counter_label.text = "项目 %d / %d" % [_selected_index + 1, OPTIONS.size()]
	_title_label.text = _option_title(option_id)
	_value_label.text = _option_value(option_id)
	_description_label.text = _option_description(option_id)
	_cost_label.text = _option_cost(option_id)
	if GameState.is_upgrade_capped(option_id):
		PARCHMENT_UI_STYLE.style_label(_cost_label, &"disabled")
	elif _option_is_affordable(option_id):
		PARCHMENT_UI_STYLE.style_label(_cost_label, &"success")
	else:
		PARCHMENT_UI_STYLE.style_label(_cost_label, &"error")
	_confirm_button.text = "咬牙 / Space\n%s" % _action_name(option_id)
	_loadout_label.text = "技能的解锁、升级与左右槽配置，请站上初始房间中的星术法阵。"


func _option_title(option_id: StringName) -> String:
	match option_id:
		&"max_health": return "升级生命上限"
		&"damage_bonus": return "提升法杖伤害"
		&"move_speed": return "升级移动速度"
		&"crit_chance": return "升级暴击率"
		&"crit_damage": return "升级暴击伤害"
		&"back": return "离开成长法阵"
	return ""


func _option_value(option_id: StringName) -> String:
	var level := GameState.get_upgrade_level(option_id)
	match option_id:
		&"max_health": return "等级%d    %.0f → %.0f生命" % [level, 10.0 + 2.0 * level, 12.0 + 2.0 * level]
		&"damage_bonus": return "等级%d    %d%% → %d%%法杖伤害" % [level, mini(500, 100 + 5 * level), mini(500, 105 + 5 * level)]
		&"move_speed": return "等级%d    %d%% → %d%%初始速度" % [level, 100 + level, mini(200, 101 + level)]
		&"crit_chance": return "等级%d    %d%% → %d%%" % [level, 20 + level, mini(100, 21 + level)]
		&"crit_damage": return "等级%d    %.1f倍 → %.1f倍" % [level, 2.0 + 0.1 * level, 2.1 + 0.1 * level]
		&"back": return "所有购买都会自动保存"
	return ""


func _option_description(option_id: StringName) -> String:
	match option_id:
		&"max_health": return "提高最大生命；购买后会立即恢复全部生命。"
		&"damage_bonus": return "每级使所有法杖攻击提高5%，最高为基础伤害的500%；不会提高技能伤害。"
		&"move_speed": return "每级增加1%初始移速，最高为初始移速的2倍。"
		&"crit_chance": return "每级增加1%暴击率，最高100%。"
		&"crit_damage": return "每级增加0.1倍暴击伤害，没有等级上限。"
		&"back": return "返回初始房间。"
	return ""


func _option_cost(option_id: StringName) -> String:
	if option_id == &"back":
		return "无需费用"
	if GameState.is_upgrade_capped(option_id):
		return "已经达到上限"
	var currency_id := GameState.get_upgrade_currency(option_id)
	var cost := GameState.get_upgrade_cost(option_id)
	return "下一级费用：%d%s%s" % [
		cost,
		GameState.currency_display_name(currency_id),
		"" if GameState.can_afford(currency_id, cost) else "（当前不足）",
	]


func _option_is_affordable(option_id: StringName) -> bool:
	if option_id == &"back":
		return true
	if GameState.is_upgrade_capped(option_id):
		return false
	var currency_id := GameState.get_upgrade_currency(option_id)
	return GameState.can_afford(currency_id, GameState.get_upgrade_cost(option_id))


func _action_name(option_id: StringName) -> String:
	if option_id == &"back":
		return "返回"
	return "购买升级"
