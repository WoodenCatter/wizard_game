class_name GrayboxWorkbenchMenu
extends Control

signal menu_closed
signal action_message(text_value: String)

const BCI_PHASE_INDICATOR_SCRIPT := preload("res://scripts/bci_phase_indicator.gd")

const OPTIONS := [
	&"max_health",
	&"attack_damage",
	&"move_speed",
	&"crit_chance",
	&"crit_damage",
	&"skill_1",
	&"skill_2",
	&"skill_3",
	&"slot_left",
	&"slot_right",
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
		&"skill_2":
			if GameState.is_skill_unlocked(&"skill_2"):
				result = GameState.purchase_upgrade(&"skill_2")
			else:
				result = GameState.unlock_skill_two()
		&"slot_left":
			var equipped_left := GameState.cycle_equipped_skill(&"left")
			result = {"success": true, "message": "左看技能已装备：%s" % GameState.skill_display_name(equipped_left)}
		&"slot_right":
			var equipped_right := GameState.cycle_equipped_skill(&"right")
			result = {"success": true, "message": "右看技能已装备：%s" % GameState.skill_display_name(equipped_right)}
		&"back":
			close_menu()
			return
		_:
			result = GameState.purchase_upgrade(option_id)
	if not result.is_empty():
		var message := String(result.get("message", ""))
		_feedback_label.text = message
		_feedback_label.add_theme_color_override("font_color", Color("#9ff0af") if bool(result.get("success", false)) else Color("#ff9c9c"))
		action_message.emit(message)
	_refresh()


func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.035, 0.06, 0.95)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var heading := Label.new()
	heading.text = "魔法工作台"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 38)
	heading.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(heading, -300.0, 38.0, 300.0, 94.0)
	add_child(heading)

	var phase_indicator := BCI_PHASE_INDICATOR_SCRIPT.new()
	phase_indicator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(phase_indicator, 22.0, 18.0, 134.0, 66.0)
	add_child(phase_indicator)

	_counter_label = _make_label(22, HORIZONTAL_ALIGNMENT_CENTER)
	_counter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_counter_label, -180.0, 94.0, 180.0, 130.0)

	var card := ColorRect.new()
	card.color = Color("#1d2940")
	card.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(card, -360.0, -185.0, 360.0, 165.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)

	_title_label = _make_label(32, HORIZONTAL_ALIGNMENT_CENTER)
	_title_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_title_label, -320.0, -142.0, 320.0, -94.0)
	_title_label.add_theme_color_override("font_color", Color("#80e5ff"))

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
	_cost_label.add_theme_color_override("font_color", Color("#ffe28a"))

	_feedback_label = _make_label(21, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_feedback_label, -330.0, 116.0, 330.0, 154.0)

	_loadout_label = _make_label(21, HORIZONTAL_ALIGNMENT_CENTER)
	_loadout_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_set_offsets(_loadout_label, -480.0, -164.0, 480.0, -126.0)

	var previous := _make_button("← 左看 / Q\n上一个", Control.PRESET_BOTTOM_LEFT, Vector4(34.0, -112.0, 214.0, -28.0))
	previous.pressed.connect(func(): navigate(-1))
	var next := _make_button("右看 / E →\n下一个", Control.PRESET_BOTTOM_RIGHT, Vector4(-214.0, -112.0, -34.0, -28.0))
	next.pressed.connect(func(): navigate(1))
	_confirm_button = _make_button("咬牙 / Space\n确认", Control.PRESET_CENTER_BOTTOM, Vector4(-115.0, -112.0, 115.0, -28.0))
	_confirm_button.pressed.connect(confirm_selection)

	var close_button := Button.new()
	close_button.text = "关闭"
	close_button.add_theme_font_size_override("font_size", 20)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(close_button, -132.0, 24.0, -28.0, 68.0)
	close_button.pressed.connect(close_menu)
	add_child(close_button)


func _make_label(font_size: int, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	_counter_label.text = "项目 %d / %d" % [_selected_index + 1, OPTIONS.size()]
	_title_label.text = _option_title(option_id)
	_value_label.text = _option_value(option_id)
	_description_label.text = _option_description(option_id)
	_cost_label.text = _option_cost(option_id)
	if GameState.is_upgrade_capped(option_id):
		_cost_label.add_theme_color_override("font_color", Color("#b9c0cc"))
	elif _option_is_affordable(option_id):
		_cost_label.add_theme_color_override("font_color", Color("#9ff0af"))
	else:
		_cost_label.add_theme_color_override("font_color", Color("#ff9c9c"))
	_confirm_button.text = "咬牙 / Space\n%s" % _action_name(option_id)
	_loadout_label.text = "当前装备    左看：%s    |    右看：%s" % [
		GameState.skill_display_name(GameState.get_equipped_skill(&"left")),
		GameState.skill_display_name(GameState.get_equipped_skill(&"right")),
	]


func _option_title(option_id: StringName) -> String:
	match option_id:
		&"max_health": return "升级生命上限"
		&"attack_damage": return "升级普通攻击伤害"
		&"move_speed": return "升级移动速度"
		&"crit_chance": return "升级暴击率"
		&"crit_damage": return "升级暴击伤害"
		&"skill_1": return "升级技能：星环爆裂"
		&"skill_2": return "技能：星辉屏障"
		&"skill_3": return "升级技能：魔能超载"
		&"slot_left": return "配置左看技能槽"
		&"slot_right": return "配置右看技能槽"
		&"back": return "离开工作台"
	return ""


func _option_value(option_id: StringName) -> String:
	var level := GameState.get_upgrade_level(option_id)
	match option_id:
		&"max_health": return "等级%d    %.0f → %.0f生命" % [level, 10.0 + 2.0 * level, 12.0 + 2.0 * level]
		&"attack_damage": return "等级%d    %.0f → %.0f伤害" % [level, 5.0 + level, 6.0 + level]
		&"move_speed": return "等级%d    %d%% → %d%%初始速度" % [level, 100 + level, mini(200, 101 + level)]
		&"crit_chance": return "等级%d    %d%% → %d%%" % [level, 20 + level, mini(100, 21 + level)]
		&"crit_damage": return "等级%d    %.1f倍 → %.1f倍" % [level, 2.0 + 0.1 * level, 2.1 + 0.1 * level]
		&"skill_1": return "等级%d    %.0f → %.0f全体伤害" % [level, 15.0 + 3.0 * level, 18.0 + 3.0 * level]
		&"skill_2":
			if not GameState.is_skill_unlocked(&"skill_2"):
				return "尚未解锁"
			return "等级%d    %.1f秒 → %.1f秒无敌" % [level, 3.0 + 0.2 * level, 3.2 + 0.2 * level]
		&"skill_3": return "等级%d    %.1f秒 → %.1f秒狂暴" % [level, 6.0 + 0.4 * level, 6.4 + 0.4 * level]
		&"slot_left": return "当前：%s" % GameState.skill_display_name(GameState.get_equipped_skill(&"left"))
		&"slot_right": return "当前：%s" % GameState.skill_display_name(GameState.get_equipped_skill(&"right"))
		&"back": return "所有购买都会自动保存"
	return ""


func _option_description(option_id: StringName) -> String:
	match option_id:
		&"max_health": return "提高最大生命；购买后会立即恢复全部生命。"
		&"attack_damage": return "提高法杖自动激光的基础伤害。"
		&"move_speed": return "每级增加1%初始移速，最高为初始移速的2倍。"
		&"crit_chance": return "每级增加1%暴击率，最高100%。"
		&"crit_damage": return "每级增加0.1倍暴击伤害，没有等级上限。"
		&"skill_1": return "对房间内全部敌人造成一次伤害，冷却6秒。"
		&"skill_2": return "无敌状态结束后才进入10秒冷却。"
		&"skill_3": return "普通攻击速度翻倍，狂暴结束后才进入10秒冷却。"
		&"slot_left", &"slot_right": return "确认后切换到下一个已解锁且未被另一槽装备的技能。"
		&"back": return "返回初始房间。"
	return ""


func _option_cost(option_id: StringName) -> String:
	if option_id in [&"slot_left", &"slot_right", &"back"]:
		return "无需费用"
	if option_id == &"skill_2" and not GameState.is_skill_unlocked(&"skill_2"):
		return "解锁费用：100钻石%s" % ("" if GameState.can_afford(&"diamond", 100) else "（当前不足）")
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
	if option_id in [&"slot_left", &"slot_right", &"back"]:
		return true
	if GameState.is_upgrade_capped(option_id):
		return false
	if option_id == &"skill_2" and not GameState.is_skill_unlocked(&"skill_2"):
		return GameState.can_afford(&"diamond", 100)
	var currency_id := GameState.get_upgrade_currency(option_id)
	return GameState.can_afford(currency_id, GameState.get_upgrade_cost(option_id))


func _action_name(option_id: StringName) -> String:
	if option_id == &"back":
		return "返回"
	if option_id in [&"slot_left", &"slot_right"]:
		return "切换技能"
	if option_id == &"skill_2" and not GameState.is_skill_unlocked(&"skill_2"):
		return "解锁"
	return "购买升级"
