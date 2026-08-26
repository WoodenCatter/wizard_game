class_name SkillTerminalMenu
extends Control

signal menu_closed
signal action_message(text_value: String)

const PARCHMENT_UI_STYLE := preload("res://scripts/ui/parchment_ui_style.gd")

const OPTIONS := [
	&"slot_left",
	&"slot_right",
	&"skill_1",
	&"skill_3",
	&"skill_bloodlust",
	&"skill_companion",
	&"skill_teleport",
	&"skill_harden",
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
			result = GameState.purchase_upgrade(option_id) if GameState.is_skill_unlocked(option_id) else GameState.unlock_skill(option_id)
	if not result.is_empty():
		var message := String(result.get("message", ""))
		_feedback_label.text = message
		PARCHMENT_UI_STYLE.style_label(_feedback_label, &"success" if bool(result.get("success", false)) else &"error")
		action_message.emit(message)
	_refresh()


func _build_ui() -> void:
	PARCHMENT_UI_STYLE.add_menu_background(self)

	var heading := _make_label(38, HORIZONTAL_ALIGNMENT_CENTER)
	heading.text = "星术法阵"
	heading.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(heading, -320.0, 48.0, 320.0, 100.0)
	PARCHMENT_UI_STYLE.style_label(heading, &"title")

	_counter_label = _make_label(21, HORIZONTAL_ALIGNMENT_CENTER)
	_counter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_counter_label, -190.0, 100.0, 190.0, 136.0)
	PARCHMENT_UI_STYLE.style_label(_counter_label, &"muted")

	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(card, -440.0, -176.0, 440.0, 162.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PARCHMENT_UI_STYLE.style_content_panel(card)
	add_child(card)

	_title_label = _make_label(32, HORIZONTAL_ALIGNMENT_CENTER)
	_title_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_title_label, -340.0, -154.0, 340.0, -104.0)
	PARCHMENT_UI_STYLE.style_label(_title_label, &"accent")

	_value_label = _make_label(25, HORIZONTAL_ALIGNMENT_CENTER)
	_value_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_value_label, -350.0, -94.0, 350.0, -42.0)

	_description_label = _make_label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_description_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_description_label, -350.0, -34.0, 350.0, 54.0)
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_cost_label = _make_label(24, HORIZONTAL_ALIGNMENT_CENTER)
	_cost_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_cost_label, -340.0, 62.0, 340.0, 106.0)

	_feedback_label = _make_label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_feedback_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_feedback_label, -350.0, 112.0, 350.0, 150.0)

	_loadout_label = _make_label(20, HORIZONTAL_ALIGNMENT_CENTER)
	_loadout_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_loadout_label, -500.0, 178.0, 500.0, 216.0)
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
	PARCHMENT_UI_STYLE.style_label(_cost_label, _cost_role(option_id))
	_confirm_button.text = "咬牙 / Space\n%s" % _action_name(option_id)
	_loadout_label.text = "当前装备    左看：%s    |    右看：%s" % [
		GameState.skill_display_name(GameState.get_equipped_skill(&"left")),
		GameState.skill_display_name(GameState.get_equipped_skill(&"right")),
	]


func _option_title(option_id: StringName) -> String:
	if option_id == &"slot_left": return "配置左看技能槽"
	if option_id == &"slot_right": return "配置右看技能槽"
	if option_id == &"back": return "离开星术法阵"
	return "%s：%s" % ["升级" if GameState.is_skill_unlocked(option_id) else "解锁", GameState.skill_display_name(option_id)]


func _option_value(option_id: StringName) -> String:
	if option_id == &"slot_left": return "当前：%s" % GameState.skill_display_name(GameState.get_equipped_skill(&"left"))
	if option_id == &"slot_right": return "当前：%s" % GameState.skill_display_name(GameState.get_equipped_skill(&"right"))
	if option_id == &"back": return "技能更改会自动保存"
	if not GameState.is_skill_unlocked(option_id): return "尚未解锁"
	var level := GameState.get_upgrade_level(option_id)
	var next_level := mini(10, level + 1)
	match option_id:
		&"skill_1": return "等级%d/10    %.0f → %.0f范围伤害" % [level, 15.0 + 3.0 * level, 15.0 + 3.0 * next_level]
		&"skill_3": return "等级%d/10    %.1f → %.1f秒狂暴" % [level, 6.0 + level, 6.0 + next_level]
		&"skill_bloodlust": return "等级%d/10    每次击杀恢复%.1f%% → %.1f%%" % [level, 2.0 + 0.6 * level, 2.0 + 0.6 * next_level]
		&"skill_companion": return "等级%d/10    生命%.1f/伤害%.0f → 生命%.1f/伤害%.0f" % [level, 10.0 + 1.5 * level, 8.0 + 1.2 * level, 10.0 + 1.5 * next_level, 8.0 + 1.2 * next_level]
		&"skill_teleport": return "等级%d/10    冷却%.1f秒 → %.1f秒" % [level, maxf(8.0, 15.0 - 0.7 * level), maxf(8.0, 15.0 - 0.7 * next_level)]
		&"skill_harden": return "等级%d/10    临时生命%.0f → %.0f" % [level, 10.0 + level, 10.0 + next_level]
	return ""


func _option_description(option_id: StringName) -> String:
	match option_id:
		&"skill_1": return "雷击角色攻击范围内的全部敌人，冷却12秒；伤害只由技能等级决定，不受法杖伤害增幅影响。"
		&"skill_3": return "普通攻击速度翻倍；持续时间结束后进入10秒冷却。"
		&"skill_bloodlust": return "持续5秒，期间每击杀一个敌人恢复一定比例的最大生命；结束后冷却20秒。"
		&"skill_companion": return "召唤可受伤的近战仆从。仆从砍击后会撤退，死亡后技能进入15秒冷却。"
		&"skill_teleport": return "瞬移到避开现有弹道、远离近战敌人且没有障碍物的位置。"
		&"skill_harden": return "获得持续8秒的临时生命；临时生命耗尽或到时后进入12秒冷却。"
		&"slot_left", &"slot_right": return "确认后切换到下一个已解锁且未被另一槽装备的技能。"
		&"back": return "返回初始房间。"
	return ""


func _option_cost(option_id: StringName) -> String:
	if option_id in [&"slot_left", &"slot_right", &"back"]:
		return "无需费用"
	if not GameState.is_skill_unlocked(option_id):
		return "解锁费用：100钻石%s" % ("" if GameState.can_afford(&"diamond", 100) else "（当前不足）")
	if GameState.is_upgrade_capped(option_id):
		return "已经达到10级上限"
	var cost := GameState.get_upgrade_cost(option_id)
	return "下一级费用：%d金币%s" % [cost, "" if GameState.can_afford(&"gold", cost) else "（当前不足）"]


func _cost_role(option_id: StringName) -> StringName:
	if option_id in [&"slot_left", &"slot_right", &"back"]:
		return &"disabled"
	if not GameState.is_skill_unlocked(option_id):
		return &"success" if GameState.can_afford(&"diamond", 100) else &"error"
	if GameState.is_upgrade_capped(option_id):
		return &"disabled"
	return &"success" if GameState.can_afford(&"gold", GameState.get_upgrade_cost(option_id)) else &"error"


func _action_name(option_id: StringName) -> String:
	if option_id == &"back": return "返回"
	if option_id in [&"slot_left", &"slot_right"]: return "切换技能"
	if not GameState.is_skill_unlocked(option_id): return "解锁"
	return "已满级" if GameState.is_upgrade_capped(option_id) else "购买升级"
