class_name GameIntroductionMenu
extends Control

signal introduction_completed(handedness: String, input_mode: String, difficulty: String)
signal menu_closed

const PARCHMENT_UI_STYLE := preload("res://scripts/ui/parchment_ui_style.gd")
const GUIDE_PAGES := [
	"你是一名魔法师。你的目标是在地牢中击杀怪兽，并且尽可能抵达更深的房间。",
	"游戏中有不同的怪物，还有各式各样的武器和道具。击杀怪物、打开宝箱都有可能掉落新武器。不同武器拥有不同的攻击方式和品质，越稀有的武器越强大。",
	"击杀怪物、打开宝箱都会获得货币。返回初始房间后，可以在两座法阵中使用货币提升属性、解锁并升级技能。",
	"你可以装备两个技能，通过【左看】与【右看】释放。通过【咬牙】可以拾取地上的武器、开启宝箱、阅读冒险指南并进入新的房间。",
]

var _guide_only := false
var _step := 0
var _draft_handedness := "left"
var _draft_input_mode := "two_hands"
var _draft_difficulty := "normal"
var _heading_label: Label
var _counter_label: Label
var _body_label: Label
var _choice_label: Label
var _description_label: Label
var _left_button: Button
var _right_button: Button
var _confirm_button: Button
var _close_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	visible = false


func open_first_run() -> void:
	_guide_only = false
	_step = 0
	_draft_handedness = String(GameState.get_setting(&"handedness", "left"))
	_draft_input_mode = String(GameState.get_setting(&"input_mode", "two_hands"))
	_draft_difficulty = "normal"
	visible = true
	_refresh()


func open_guide() -> void:
	_guide_only = true
	_step = 0
	visible = true
	_refresh()


func handle_action(action_type: int) -> void:
	if not visible:
		return
	match action_type:
		0: navigate(-1)
		1: navigate(1)
		2: confirm_selection()


func navigate(direction: int) -> void:
	if not visible:
		return
	if _guide_only:
		_step = clampi(_step + direction, 0, GUIDE_PAGES.size() - 1)
	elif _step == 7:
		if direction < 0:
			_step = 6
		else:
			_finish_introduction()
			return
	else:
		# 首次建档中，左看/右看始终承担“上一步/下一步”；具体选项只由咬牙切换。
		_step = clampi(_step + direction, 0, 7)
	_refresh()


func confirm_selection() -> void:
	if not visible:
		return
	if _guide_only:
		if _step < GUIDE_PAGES.size() - 1:
			_step += 1
			_refresh()
		else:
			close_menu()
		return
	if _is_choice_step():
		_toggle_choice()
		_refresh()
		return
	if _step < GUIDE_PAGES.size():
		_step += 1
		_refresh()
		return
	if _step == 7:
		# 确认页的咬牙是“从头重读”，避免误触直接开始游戏。
		_draft_handedness = String(GameState.get_setting(&"handedness", "left"))
		_draft_input_mode = String(GameState.get_setting(&"input_mode", "two_hands"))
		_draft_difficulty = "normal"
		_step = 0
		_refresh()


func _finish_introduction() -> void:
	visible = false
	introduction_completed.emit(_draft_handedness, _draft_input_mode, _draft_difficulty)


func close_menu() -> void:
	if not visible or not _guide_only:
		return
	visible = false
	menu_closed.emit()


func _is_choice_step() -> bool:
	return not _guide_only and _step in [4, 5, 6]


func _toggle_choice() -> void:
	match _step:
		4: _draft_handedness = "right" if _draft_handedness == "left" else "left"
		5: _draft_input_mode = "headset" if _draft_input_mode == "two_hands" else "two_hands"
		6: _draft_difficulty = "easy" if _draft_difficulty == "normal" else "normal"


func _build_ui() -> void:
	PARCHMENT_UI_STYLE.add_menu_background(self)
	_heading_label = _make_label(40)
	_heading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_heading_label, -420.0, 46.0, 420.0, 102.0)
	PARCHMENT_UI_STYLE.style_label(_heading_label, &"title")

	_counter_label = _make_label(21)
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_counter_label, -240.0, 102.0, 240.0, 138.0)
	PARCHMENT_UI_STYLE.style_label(_counter_label, &"muted")

	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(card, -470.0, -180.0, 470.0, 150.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PARCHMENT_UI_STYLE.style_content_panel(card)
	add_child(card)

	_body_label = _make_label(29)
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_body_label, -400.0, -142.0, 400.0, 40.0)

	_choice_label = _make_label(34)
	_choice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choice_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_choice_label, -390.0, -78.0, 390.0, -20.0)
	PARCHMENT_UI_STYLE.style_label(_choice_label, &"accent")

	_description_label = _make_label(22)
	_description_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_description_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description_label.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(_description_label, -400.0, 4.0, 400.0, 112.0)

	_left_button = _make_button("【左看】上一页", Vector4(-440.0, 220.0, -150.0, 292.0))
	_left_button.pressed.connect(func(): navigate(-1))
	_confirm_button = _make_button("【咬牙】继续", Vector4(-135.0, 220.0, 135.0, 292.0))
	_confirm_button.pressed.connect(confirm_selection)
	_right_button = _make_button("【右看】下一页", Vector4(150.0, 220.0, 440.0, 292.0))
	_right_button.pressed.connect(func(): navigate(1))

	_close_button = Button.new()
	_close_button.text = "关闭"
	_close_button.add_theme_font_size_override("font_size", 21)
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(_close_button, -150.0, 42.0, -50.0, 88.0)
	PARCHMENT_UI_STYLE.style_button(_close_button)
	_close_button.pressed.connect(close_menu)
	add_child(_close_button)


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PARCHMENT_UI_STYLE.style_label(label)
	add_child(label)
	return label


func _make_button(text_value: String, offsets: Vector4) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 22)
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_preset(Control.PRESET_CENTER)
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
	_close_button.visible = _guide_only
	if _guide_only or _step < GUIDE_PAGES.size():
		_heading_label.text = "冒险指南"
		_counter_label.text = "第 %d / %d 页" % [_step + 1, GUIDE_PAGES.size()]
		_body_label.text = GUIDE_PAGES[_step]
		_body_label.visible = true
		_choice_label.visible = false
		_description_label.visible = false
		_left_button.text = "【左看】上一页"
		_right_button.text = "【右看】下一页"
		_confirm_button.text = "【咬牙】关闭" if _guide_only and _step == GUIDE_PAGES.size() - 1 else "【咬牙】继续"
		return

	_body_label.visible = false
	_choice_label.visible = true
	_description_label.visible = true
	_left_button.text = "【左看】返回上一步"
	_right_button.text = "【右看】进入下一步"
	_confirm_button.text = "【咬牙】切换选择"
	match _step:
		4:
			_heading_label.text = "选择轮盘侧别"
			_counter_label.text = "初始设置 1 / 3"
			_choice_label.text = "左手操控轮盘" if _draft_handedness == "left" else "右手操控轮盘"
			_description_label.text = "请选择您能够使用的手。进入游戏后仍可在设置中随时修改。"
		5:
			_heading_label.text = "选择游戏模式"
			_counter_label.text = "初始设置 2 / 3"
			_choice_label.text = "双手模式" if _draft_input_mode == "two_hands" else "耳机模式"
			_description_label.text = "双手模式把操作按钮集中在轮盘另一侧；耳机模式把左右技能提示分别放在屏幕两侧。"
		6:
			_heading_label.text = "选择游戏难度"
			_counter_label.text = "初始设置 3 / 3"
			_choice_label.text = "简单难度" if _draft_difficulty == "easy" else "普通难度"
			_description_label.text = "简单难度会解锁全部技能，并让所有技能达到3级、基础属性达到5级。普通难度从默认成长开始。"
		7:
			_heading_label.text = "准备开始冒险"
			_counter_label.text = "设置确认"
			_choice_label.text = "%s · %s · %s" % [
				"左手轮盘" if _draft_handedness == "left" else "右手轮盘",
				"双手模式" if _draft_input_mode == "two_hands" else "耳机模式",
				"简单难度" if _draft_difficulty == "easy" else "普通难度",
			]
			_description_label.text = "【右看】保存设置并进入游戏；【左看】返回难度选择；【咬牙】从冒险指南第一页重新开始。"
			_left_button.text = "【左看】返回难度"
			_right_button.text = "【右看】进入游戏"
			_confirm_button.text = "【咬牙】重读指南"
