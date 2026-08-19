extends Node2D

enum RoomMode { HUB, COMBAT }

const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")
const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")
const JOYSTICK_SCRIPT := preload("res://scripts/virtual_joystick.gd")
const WORKBENCH_MENU_SCRIPT := preload("res://scripts/workbench_menu.gd")
const ACCESSIBILITY_MENU_SCRIPT := preload("res://scripts/accessibility_menu.gd")
const HEADSET_DEVICE_MENU_SCRIPT := preload("res://scripts/headset_device_menu.gd")
const BCI_CUE_INDICATOR_SCRIPT := preload("res://scripts/bci_phase_indicator.gd")
const CHEST_SCENE := preload("res://scenes/entities/chest.tscn")
const DAMAGE_NUMBER_SCENE := preload("res://scenes/effects/damage_number.tscn")
const LASER_EFFECT_SCENE := preload("res://scenes/effects/laser_effect.tscn")
const THUNDER_EFFECT_SCENE := preload("res://scenes/effects/thunder_effect.tscn")
const CURRENCY_PICKUP_SCENE := preload("res://scenes/entities/currency_pickup.tscn")
const ROOM_VISUAL_SCENE := preload("res://scenes/world/graybox_room.tscn")
const DEFAULT_ENEMY_ARCHETYPE := preload("res://data/enemies/graybox_slime.tres")
const DEFAULT_ROOM_RULES := preload("res://data/rooms/default_room_rules.tres")
const SKILL_ONE_COOLDOWN := 6.0
const SKILL_TWO_COOLDOWN := 10.0
const SKILL_THREE_COOLDOWN := 10.0
const BASE_ATTACK_INTERVAL := 0.9
const INTERACTION_DISTANCE := 92.0

var room_mode := RoomMode.HUB
var room_number := 0
var room_rect := Rect2(80.0, 100.0, 1120.0, 520.0)
var player: GrayboxPlayer
var enemies: Array[GrayboxEnemy] = []
var room_visual: Node2D
var joystick: GrayboxJoystick
var chest: Variant
var room_cleared := false
var _room_has_chest := false
var _room_has_elite := false
var _force_next_chest := false
var _force_next_elite := false

var _attack_timer := 0.35
var _skill_one_cooldown := 0.0
var _skill_two_cooldown := 0.0
var _skill_two_active := 0.0
var _skill_three_cooldown := 0.0
var _skill_three_active := 0.0
var _beam_timer := 0.0
var _beam_start := Vector2.ZERO
var _beam_end := Vector2.ZERO
var _coins: Array[Node] = []
var _pending_collected_currencies := {"silver": 0, "gold": 0, "diamond": 0}

var _health_label: Label
var _room_label: Label
var _currency_label: Label
var _prompt_label: Label
var _message_label: Label
var _bci_status_label: Label
var _left_button: Button
var _right_button: Button
var _clench_button: Button
var _pause_overlay: ColorRect
var _workbench_menu: Variant
var _accessibility_menu: Variant
var _headset_device_menu: Variant
var _reset_confirm_until_msec := 0
var _force_chest_button: Button
var _force_elite_button: Button
var _ui_root: Control
var _safe_ui_root: Control
var _pause_nav_buttons: Array[Button] = []
var _pause_nav_index := 0
var _bci_result_text := ""
var _bci_result_until_msec := 0


func _ready() -> void:
	# Main是完整战斗层的根节点。保持PAUSABLE，让玩家、怪物、掉落物、
	# 伤害数字以及以后作为子节点加入的BGM统一随SceneTree暂停。
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	InputRouter.action_received.connect(_on_action_received)
	InputRouter.pause_requested.connect(_toggle_pause_menu)
	GameState.data_changed.connect(_on_game_state_changed)
	GameState.settings_changed.connect(_apply_accessibility_settings)
	HeadsetBridge.classification_received.connect(_on_bci_classification_received)
	HeadsetBridge.classification_rejected.connect(_on_bci_classification_rejected)
	_create_room_visual()
	_create_player()
	_create_ui()
	_apply_persistent_stats(true)
	_on_viewport_size_changed()
	_enter_hub("欢迎回来。移动到右侧大门附近，按“咬牙”开始。")
	queue_redraw()


func _process(delta: float) -> void:
	_update_bci_status()
	if is_instance_valid(_workbench_menu) and _workbench_menu.visible:
		player.movement_input = Vector2.ZERO
		_update_hud()
		return

	_update_player_movement()
	_update_timers(delta)
	_update_auto_attack(delta)
	_update_coins(delta)
	_update_interaction_prompt()
	_update_hud()


func _draw() -> void:
	if _beam_timer > 0.0:
		pass


func _create_room_visual() -> void:
	room_visual = get_node_or_null("RoomVisual") as Node2D
	if room_visual == null:
		room_visual = ROOM_VISUAL_SCENE.instantiate() as Node2D
		room_visual.name = "RoomVisual"
		add_child(room_visual)
		move_child(room_visual, 0)
	_refresh_room_visual()


func _create_player() -> void:
	player = get_node_or_null("Player") as GrayboxPlayer
	if player == null:
		player = PLAYER_SCENE.instantiate() as GrayboxPlayer
		player.name = "Player"
		add_child(player)
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_player_died)


func _create_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui_root)
	_safe_ui_root = Control.new()
	_safe_ui_root.name = "SafeArea"
	_safe_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_safe_ui_root)

	_health_label = _make_label(_safe_ui_root, Vector2(28.0, 18.0), Vector2(320.0, 44.0), 26)
	var hud_cue_indicator := BCI_CUE_INDICATOR_SCRIPT.new()
	hud_cue_indicator.name = "BciCueIndicator"
	hud_cue_indicator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_set_offsets(hud_cue_indicator, 238.0, 16.0, 350.0, 64.0)
	_safe_ui_root.add_child(hud_cue_indicator)
	_room_label = _make_label(_safe_ui_root, Vector2(-150.0, 18.0), Vector2(300.0, 44.0), 26)
	_room_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_room_label, -150.0, 18.0, 150.0, 62.0)
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_currency_label = _make_label(_safe_ui_root, Vector2(-430.0, 22.0), Vector2(260.0, 40.0), 23)
	_currency_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(_currency_label, -430.0, 22.0, -170.0, 62.0)
	_currency_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var pause_button := Button.new()
	pause_button.text = "设置 / 暂停"
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(pause_button, -150.0, 14.0, -18.0, 62.0)
	pause_button.add_theme_font_size_override("font_size", 20)
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.pressed.connect(_show_pause_menu)
	_safe_ui_root.add_child(pause_button)

	_message_label = _make_label(_safe_ui_root, Vector2(-330.0, 72.0), Vector2(660.0, 42.0), 22)
	_message_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_message_label, -330.0, 72.0, 330.0, 114.0)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_color_override("font_color", Color("#ffe28a"))
	_bci_status_label = _make_label(_safe_ui_root, Vector2(-360.0, 114.0), Vector2(720.0, 34.0), 18)
	_bci_status_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_bci_status_label, -360.0, 114.0, 360.0, 148.0)
	_bci_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bci_status_label.add_theme_color_override("font_color", Color("#8deeff"))
	_prompt_label = _make_label(_safe_ui_root, Vector2(-330.0, -142.0), Vector2(660.0, 38.0), 22)
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_set_offsets(_prompt_label, -330.0, -142.0, 330.0, -104.0)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", Color("#a8f0ff"))

	joystick = GrayboxJoystick.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_set_offsets(joystick, 24.0, -210.0, 204.0, -30.0)
	_safe_ui_root.add_child(joystick)

	_left_button = _make_action_button(_safe_ui_root, "左看\n星环爆裂", Vector2(-500.0, -112.0))
	_left_button.pressed.connect(func(): InputRouter.submit_test_action(InputRouter.ActionType.LOOK_LEFT, "tablet_button"))
	_right_button = _make_action_button(_safe_ui_root, "右看\n魔能超载", Vector2(-332.0, -112.0))
	_right_button.pressed.connect(func(): InputRouter.submit_test_action(InputRouter.ActionType.LOOK_RIGHT, "tablet_button"))
	_clench_button = _make_action_button(_safe_ui_root, "咬牙\n交互", Vector2(-164.0, -112.0))
	_clench_button.pressed.connect(func(): InputRouter.submit_test_action(InputRouter.ActionType.CLENCH, "tablet_button"))

	_create_pause_overlay(_ui_root)
	_workbench_menu = WORKBENCH_MENU_SCRIPT.new()
	_workbench_menu.menu_closed.connect(_on_workbench_closed)
	_workbench_menu.action_message.connect(_on_workbench_action_message)
	_ui_root.add_child(_workbench_menu)
	_accessibility_menu = ACCESSIBILITY_MENU_SCRIPT.new()
	_accessibility_menu.menu_closed.connect(_on_accessibility_menu_closed)
	_accessibility_menu.headset_device_requested.connect(_show_headset_device_menu)
	_ui_root.add_child(_accessibility_menu)
	_headset_device_menu = HEADSET_DEVICE_MENU_SCRIPT.new()
	_headset_device_menu.menu_closed.connect(_on_headset_device_menu_closed)
	_ui_root.add_child(_headset_device_menu)
	_apply_safe_area()
	_apply_accessibility_settings()


func _make_label(parent: Control, position_value: Vector2, size_value: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = position_value
	label.size = size_value
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _make_action_button(parent: Control, text_value: String, position_value: Vector2) -> Button:
	var button := Button.new()
	button.text = text_value
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_set_offsets(button, position_value.x, position_value.y, position_value.x + 150.0, position_value.y + 88.0)
	button.add_theme_font_size_override("font_size", 20)
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button


func _create_pause_overlay(parent: Control) -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.color = Color(0.03, 0.04, 0.07, 0.92)
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_overlay.visible = false
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(_pause_overlay)

	var title := Label.new()
	title.text = "游戏已暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(title, -230.0, -282.0, 230.0, -222.0)
	_pause_overlay.add_child(title)

	var note := Label.new()
	note.text = "开发测试工具：可直接增加货币以检验工作台"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 19)
	note.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(note, -340.0, -220.0, 340.0, -180.0)
	_pause_overlay.add_child(note)

	var add_silver := _make_pause_button("+50 银币", Vector4(-330.0, -166.0, -120.0, -114.0))
	add_silver.pressed.connect(func(): GameState.add_currency(&"silver", 50))
	var add_gold := _make_pause_button("+20 金币", Vector4(-105.0, -166.0, 105.0, -114.0))
	add_gold.pressed.connect(func(): GameState.add_currency(&"gold", 20))
	var add_diamond := _make_pause_button("+100 钻石", Vector4(120.0, -166.0, 330.0, -114.0))
	add_diamond.pressed.connect(func(): GameState.add_currency(&"diamond", 100))

	_force_chest_button = _make_pause_button("下房：随机宝箱", Vector4(-260.0, -98.0, -10.0, -46.0))
	_force_chest_button.pressed.connect(_toggle_force_chest)
	_force_elite_button = _make_pause_button("下房：随机精英", Vector4(10.0, -98.0, 260.0, -46.0))
	_force_elite_button.pressed.connect(_toggle_force_elite)

	var resume := _make_pause_button("继续游戏", Vector4(-150.0, -30.0, 150.0, 26.0))
	resume.add_theme_font_size_override("font_size", 24)
	resume.pressed.connect(_hide_pause_menu)
	_register_pause_nav_button(resume)

	var accessibility := _make_pause_button("无障碍 / 脑电设置", Vector4(-150.0, 38.0, 150.0, 94.0))
	accessibility.add_theme_font_size_override("font_size", 23)
	accessibility.pressed.connect(_show_accessibility_menu)
	_register_pause_nav_button(accessibility)

	var home := _make_pause_button("返回初始房间", Vector4(-150.0, 106.0, 150.0, 162.0))
	home.add_theme_font_size_override("font_size", 24)
	home.pressed.connect(_return_home_from_pause)
	_register_pause_nav_button(home)

	var reset_save := _make_pause_button("重置永久存档", Vector4(-150.0, 174.0, 150.0, 226.0))
	reset_save.pressed.connect(func(): _request_reset_save(reset_save))
	_register_pause_nav_button(reset_save)


func _make_pause_button(text_value: String, offsets: Vector4) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 21)
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(button, offsets.x, offsets.y, offsets.z, offsets.w)
	_pause_overlay.add_child(button)
	return button


func _register_pause_nav_button(button: Button) -> void:
	# 不使用Godot原生键盘焦点：否则同一次Space既会点击焦点按钮，
	# 又会作为“咬牙”进入InputRouter，造成一次输入触发两次操作。
	button.focus_mode = Control.FOCUS_NONE
	_pause_nav_buttons.append(button)


func _set_pause_nav_index(index: int) -> void:
	if _pause_nav_buttons.is_empty():
		return
	_pause_nav_index = wrapi(index, 0, _pause_nav_buttons.size())
	for button_index in range(_pause_nav_buttons.size()):
		var button := _pause_nav_buttons[button_index]
		var selected := button_index == _pause_nav_index
		button.add_theme_color_override("font_color", Color("#ffe28a") if selected else Color.WHITE)
		button.add_theme_color_override("font_hover_color", Color("#fff1b8") if selected else Color.WHITE)
		button.add_theme_constant_override("outline_size", 3 if selected else 0)
		button.add_theme_color_override("font_outline_color", Color("#8a6420"))


func _navigate_pause_menu(direction: int) -> void:
	_set_pause_nav_index(_pause_nav_index + direction)


func _confirm_pause_selection() -> void:
	if not _pause_nav_buttons.is_empty():
		_pause_nav_buttons[_pause_nav_index].pressed.emit()


func _request_reset_save(button: Button) -> void:
	var now := Time.get_ticks_msec()
	if now <= _reset_confirm_until_msec:
		_reset_confirm_until_msec = 0
		button.text = "重置永久存档"
		GameState.reset_save_data()
		_hide_pause_menu()
		_enter_hub("永久存档已经重置。")
	else:
		_reset_confirm_until_msec = now + 4000
		button.text = "再次点击确认重置"


func _toggle_force_chest() -> void:
	_force_next_chest = not _force_next_chest
	_update_force_button_text()


func _toggle_force_elite() -> void:
	_force_next_elite = not _force_next_elite
	_update_force_button_text()


func _update_force_button_text() -> void:
	if is_instance_valid(_force_chest_button):
		_force_chest_button.text = "下房：强制宝箱 ✓" if _force_next_chest else "下房：随机宝箱"
	if is_instance_valid(_force_elite_button):
		_force_elite_button.text = "下房：强制精英 ✓" if _force_next_elite else "下房：随机精英"


func _set_offsets(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


func _apply_safe_area() -> void:
	if not is_instance_valid(_safe_ui_root):
		return
	_safe_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport_size := get_viewport_rect().size
	var screen_size: Vector2i = DisplayServer.screen_get_size()
	var safe_area: Rect2i = DisplayServer.get_display_safe_area()
	if screen_size.x <= 0 or screen_size.y <= 0 or safe_area.size.x <= 0 or safe_area.size.y <= 0:
		_set_offsets(_safe_ui_root, 0.0, 0.0, 0.0, 0.0)
		return
	var scale_to_viewport := Vector2(viewport_size.x / float(screen_size.x), viewport_size.y / float(screen_size.y))
	var left_inset := maxf(0.0, float(safe_area.position.x) * scale_to_viewport.x)
	var top_inset := maxf(0.0, float(safe_area.position.y) * scale_to_viewport.y)
	var right_inset := maxf(0.0, float(screen_size.x - safe_area.end.x) * scale_to_viewport.x)
	var bottom_inset := maxf(0.0, float(screen_size.y - safe_area.end.y) * scale_to_viewport.y)
	_set_offsets(_safe_ui_root, left_inset, top_inset, -right_inset, -bottom_inset)


func _update_player_movement() -> void:
	var keyboard := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	)
	player.movement_input = (keyboard + joystick.output_vector).limit_length(1.0)


func _update_timers(delta: float) -> void:
	_skill_one_cooldown = maxf(0.0, _skill_one_cooldown - delta)
	if _skill_two_active > 0.0:
		_skill_two_active = maxf(0.0, _skill_two_active - delta)
		if _skill_two_active <= 0.0:
			player.set_invulnerable(false)
			_skill_two_cooldown = SKILL_TWO_COOLDOWN
			_show_message("星辉屏障结束，开始冷却。", 1.5)
	else:
		_skill_two_cooldown = maxf(0.0, _skill_two_cooldown - delta)
	if _skill_three_active > 0.0:
		_skill_three_active = maxf(0.0, _skill_three_active - delta)
		if _skill_three_active <= 0.0:
			player.attack_speed_multiplier = 1.0
			_skill_three_cooldown = SKILL_THREE_COOLDOWN
			_show_message("魔能超载结束，开始冷却。", 1.5)
	else:
		_skill_three_cooldown = maxf(0.0, _skill_three_cooldown - delta)
	_beam_timer = maxf(0.0, _beam_timer - delta)
	if _beam_timer > 0.0:
		queue_redraw()


func _update_auto_attack(delta: float) -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		return
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return

	var target := _nearest_enemy()
	if not is_instance_valid(target):
		return
	var is_critical := randf() < GameState.get_crit_chance()
	var damage := GameState.get_attack_damage()
	if is_critical:
		damage *= GameState.get_crit_damage()
	_beam_start = player.get_staff_tip_global_position()
	_beam_end = target.global_position
	_spawn_laser_effect(_beam_start, _beam_end)
	target.take_damage(damage, is_critical)
	_attack_timer = BASE_ATTACK_INTERVAL / player.attack_speed_multiplier
	queue_redraw()


func _spawn_laser_effect(start_position: Vector2, end_position: Vector2) -> void:
	var effect := LASER_EFFECT_SCENE.instantiate()
	effect.add_to_group("combat_effects")
	add_child(effect)
	effect.configure(start_position, end_position)


func _nearest_enemy() -> GrayboxEnemy:
	var nearest: GrayboxEnemy
	var nearest_distance := INF
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance := player.global_position.distance_squared_to(enemy.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = enemy
	return nearest


func _update_coins(delta: float) -> void:
	# 钱币节点自行处理1秒等待和吸附；主场景只负责批量写入已收集货币。
	for index in range(_coins.size() - 1, -1, -1):
		if not is_instance_valid(_coins[index]):
			_coins.remove_at(index)
	GameState.add_currencies(_pending_collected_currencies)
	_pending_collected_currencies = {"silver": 0, "gold": 0, "diamond": 0}


func _on_action_received(action_type: InputRouter.ActionType, _source: String, _captured_at_msec: int, _confidence: float) -> void:
	if get_tree().paused:
		if is_instance_valid(_headset_device_menu) and _headset_device_menu.visible:
			match action_type:
				InputRouter.ActionType.LOOK_LEFT:
					_headset_device_menu.navigate(-1)
				InputRouter.ActionType.LOOK_RIGHT:
					_headset_device_menu.navigate(1)
				InputRouter.ActionType.CLENCH:
					_headset_device_menu.confirm_selection()
		elif is_instance_valid(_accessibility_menu) and _accessibility_menu.visible:
			match action_type:
				InputRouter.ActionType.LOOK_LEFT:
					_accessibility_menu.navigate(-1)
				InputRouter.ActionType.LOOK_RIGHT:
					_accessibility_menu.navigate(1)
				InputRouter.ActionType.CLENCH:
					_accessibility_menu.confirm_selection()
		elif is_instance_valid(_pause_overlay) and _pause_overlay.visible:
			match action_type:
				InputRouter.ActionType.LOOK_LEFT:
					_navigate_pause_menu(-1)
				InputRouter.ActionType.LOOK_RIGHT:
					_navigate_pause_menu(1)
				InputRouter.ActionType.CLENCH:
					_confirm_pause_selection()
		return
	if is_instance_valid(_workbench_menu) and _workbench_menu.visible:
		match action_type:
			InputRouter.ActionType.LOOK_LEFT:
				_workbench_menu.navigate(-1)
			InputRouter.ActionType.LOOK_RIGHT:
				_workbench_menu.navigate(1)
			InputRouter.ActionType.CLENCH:
				_workbench_menu.confirm_selection()
		return
	match action_type:
		InputRouter.ActionType.LOOK_LEFT:
			_cast_equipped_skill(&"left")
		InputRouter.ActionType.LOOK_RIGHT:
			_cast_equipped_skill(&"right")
		InputRouter.ActionType.CLENCH:
			_interact()


func _cast_equipped_skill(slot: StringName) -> void:
	match GameState.get_equipped_skill(slot):
		&"skill_1":
			_cast_skill_one()
		&"skill_2":
			_cast_skill_two()
		&"skill_3":
			_cast_skill_three()


func _cast_skill_one() -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		_show_message("星环爆裂需要房间内存在敌人。", 1.2)
		return
	if _skill_one_cooldown > 0.0:
		_show_message("星环爆裂还在冷却。", 1.0)
		return
	_skill_one_cooldown = SKILL_ONE_COOLDOWN
	player.play_cast_animation()
	_spawn_thunder_burst(6)
	var damage := GameState.get_skill_one_damage()
	for enemy in enemies.duplicate():
		if is_instance_valid(enemy):
			enemy.take_damage(damage)
	_show_message("星环爆裂！全体敌人受到%.0f点伤害。" % damage, 1.5)


func _spawn_thunder_burst(strike_count: int) -> void:
	for index in range(strike_count):
		var effect := THUNDER_EFFECT_SCENE.instantiate()
		effect.add_to_group("combat_effects")
		add_child(effect)
		effect.global_position = Vector2(
			randf_range(room_rect.position.x + 70.0, room_rect.end.x - 70.0),
			randf_range(room_rect.position.y + 100.0, room_rect.end.y - 80.0)
		)
		effect.start(float(index) * 0.045 + randf_range(0.0, 0.04))


func _cast_skill_two() -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		_show_message("星辉屏障只能在战斗中发动。", 1.2)
		return
	if _skill_two_active > 0.0 or _skill_two_cooldown > 0.0:
		_show_message("星辉屏障尚未就绪。", 1.0)
		return
	_skill_two_active = GameState.get_skill_two_duration()
	player.play_cast_animation()
	player.set_invulnerable(true)
	_show_message("星辉屏障！进入%.1f秒无敌状态。" % _skill_two_active, 1.5)


func _cast_skill_three() -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		_show_message("魔能超载只能在战斗中发动。", 1.2)
		return
	if _skill_three_active > 0.0 or _skill_three_cooldown > 0.0:
		_show_message("魔能超载尚未就绪。", 1.0)
		return
	_skill_three_active = GameState.get_skill_three_duration()
	player.play_cast_animation()
	player.attack_speed_multiplier = 2.0
	_show_message("魔能超载！普通攻击速度翻倍%.1f秒。" % _skill_three_active, 1.5)


func _interact() -> void:
	if room_mode == RoomMode.HUB:
		if player.global_position.distance_to(_workbench_position()) <= INTERACTION_DISTANCE:
			_workbench_menu.open_menu()
			player.movement_input = Vector2.ZERO
		elif player.global_position.distance_to(_right_door_position()) <= INTERACTION_DISTANCE:
			_enter_combat_room(1)
		else:
			_show_message("附近没有可以交互的物体。", 1.2)
	elif room_cleared:
		if is_instance_valid(chest) and not chest.opened and player.global_position.distance_to(chest.global_position) <= INTERACTION_DISTANCE:
			_open_chest()
		elif player.global_position.distance_to(_right_door_position()) <= INTERACTION_DISTANCE:
			_collect_remaining_coins()
			_enter_combat_room(room_number + 1)
		else:
			_show_message("靠近已经解锁的宝箱或右侧大门进行交互。", 1.2)
	else:
		_show_message("先清理怪物，或靠近已经开启的右侧大门。", 1.2)


func _update_interaction_prompt() -> void:
	if room_mode == RoomMode.HUB:
		if player.global_position.distance_to(_workbench_position()) <= INTERACTION_DISTANCE:
			_prompt_label.text = "咬牙 / Space：查看工作台"
		elif player.global_position.distance_to(_right_door_position()) <= INTERACTION_DISTANCE:
			_prompt_label.text = "咬牙 / Space：进入第1战斗房"
		else:
			_prompt_label.text = "移动到工作台或右侧大门附近进行交互"
	elif room_cleared:
		if is_instance_valid(chest) and not chest.opened:
			if player.global_position.distance_to(chest.global_position) <= INTERACTION_DISTANCE:
				_prompt_label.text = "咬牙 / Space：开启宝箱"
			else:
				_prompt_label.text = "宝箱已解锁；可以开箱或前往右侧大门"
		else:
			_prompt_label.text = "房间已清理；靠近右侧大门并咬牙进入下一房间"
	else:
		_prompt_label.text = "WASD/方向键或轮盘移动 · Q/E使用技能"


func _enter_hub(message: String = "已返回初始房间。") -> void:
	_clear_enemies()
	_clear_damage_numbers()
	_clear_chest()
	_clear_currency_pickups()
	room_mode = RoomMode.HUB
	room_number = 0
	room_cleared = true
	_room_has_chest = false
	_room_has_elite = false
	_reset_combat_state()
	player.room_bounds = room_rect
	player.global_position = Vector2(room_rect.position.x + 180.0, room_rect.get_center().y)
	player.restore_full_health()
	_show_message(message, 3.0)
	_refresh_room_visual()
	queue_redraw()


func _enter_combat_room(number: int) -> void:
	_clear_enemies()
	_clear_damage_numbers()
	_clear_chest()
	_clear_currency_pickups()
	room_mode = RoomMode.COMBAT
	room_number = number
	room_cleared = false
	_room_has_chest = _force_next_chest or randf() < float(DEFAULT_ROOM_RULES.chest_chance)
	_room_has_elite = _force_next_elite or randf() < float(DEFAULT_ROOM_RULES.elite_chance)
	_force_next_chest = false
	_force_next_elite = false
	_update_force_button_text()
	player.room_bounds = room_rect
	player.global_position = Vector2(room_rect.position.x + 90.0, room_rect.get_center().y)
	var enemy_count: int = int(DEFAULT_ROOM_RULES.normal_enemy_count(number))
	var total_enemy_count := enemy_count + (1 if _room_has_elite else 0)
	for index in range(enemy_count):
		_spawn_enemy(index, total_enemy_count, false)
	if _room_has_elite:
		_spawn_enemy(enemy_count, total_enemy_count, true)
	if _room_has_chest:
		_spawn_chest()
	var event_text := ""
	if _room_has_chest:
		event_text += " 发现宝箱。"
	if _room_has_elite:
		event_text += " 精英怪出现！"
	_show_message("第%d房：入口和出口已经关闭。%s" % [room_number, event_text], 2.5)
	_refresh_room_visual()
	queue_redraw()


func _spawn_enemy(index: int, count: int, is_elite: bool = false) -> void:
	var enemy := ENEMY_SCENE.instantiate() as GrayboxEnemy
	enemy.name = "Elite_%d" % index if is_elite else "Enemy_%d" % index
	add_child(enemy)
	enemy.configure(player, room_rect, room_number, is_elite, DEFAULT_ENEMY_ARCHETYPE)
	var rows := int(DEFAULT_ROOM_RULES.enemy_rows)
	var column := int(index / rows)
	var row := index % rows
	var spacing_x := float(DEFAULT_ROOM_RULES.enemy_spacing_x)
	var start_x := room_rect.end.x - 230.0 - float(maxi(0, int((count - 1) / rows))) * spacing_x
	enemy.global_position = Vector2(start_x + float(column) * spacing_x, room_rect.get_center().y - 75.0 + float(row) * 150.0)
	enemy.defeated.connect(_on_enemy_defeated)
	enemy.damaged.connect(_on_enemy_damaged)
	enemies.append(enemy)


func _spawn_chest() -> void:
	chest = CHEST_SCENE.instantiate()
	chest.name = "RoomChest"
	add_child(chest)
	chest.global_position = Vector2(room_rect.get_center().x - 30.0, room_rect.position.y + 92.0)


func _on_enemy_defeated(enemy: GrayboxEnemy, drop_position: Vector2) -> void:
	var was_elite := enemy.is_elite
	enemies.erase(enemy)
	if was_elite:
		_spawn_loot(&"silver", randi_range(8, 12), drop_position)
		_spawn_loot(&"gold", randi_range(2, 4), drop_position)
		_spawn_loot(&"diamond", randi_range(10, 15), drop_position)
	else:
		_spawn_loot(&"silver", 1, drop_position)
	if enemies.is_empty():
		room_cleared = true
		if is_instance_valid(chest):
			chest.unlock()
			_show_message("房间清理完成！宝箱和右侧大门已经解锁。", 2.5)
		else:
			_show_message("房间清理完成！右侧大门已经开启。", 2.5)
		_refresh_room_visual()
		queue_redraw()


func _on_enemy_damaged(_enemy: GrayboxEnemy, amount: float, is_critical: bool, hit_position: Vector2) -> void:
	var number = DAMAGE_NUMBER_SCENE.instantiate()
	number.add_to_group("damage_numbers")
	add_child(number)
	number.global_position = hit_position
	number.configure(amount, is_critical)


func _open_chest() -> void:
	if not is_instance_valid(chest) or not chest.try_open():
		return
	_spawn_loot(&"silver", randi_range(4, 7), chest.global_position)
	_spawn_loot(&"gold", randi_range(1, 2), chest.global_position)
	_show_message("宝箱开启！银币和金币将在1秒后自动吸附。", 2.2)


func _spawn_loot(currency_id: StringName, count: int, origin: Vector2) -> void:
	for index in range(count):
		var angle := randf_range(0.0, TAU)
		var radius := randf_range(12.0, 48.0)
		var pickup_position := origin + Vector2.from_angle(angle) * radius
		var pickup: Node2D = CURRENCY_PICKUP_SCENE.instantiate() as Node2D
		pickup.name = "%sPickup" % String(currency_id).capitalize()
		add_child(pickup)
		pickup.global_position = pickup_position
		pickup.configure(currency_id, 1, player, 1.0)
		pickup.collected.connect(_on_currency_pickup_collected)
		_coins.append(pickup)


func _on_currency_pickup_collected(pickup: Node) -> void:
	_coins.erase(pickup)
	if _pending_collected_currencies.has(pickup.currency):
		_pending_collected_currencies[pickup.currency] += pickup.amount


func _on_player_health_changed(_current: float, _maximum: float) -> void:
	_update_hud()


func _on_game_state_changed() -> void:
	_apply_persistent_stats(room_mode == RoomMode.HUB)
	_update_hud()


func _apply_accessibility_settings() -> void:
	if not is_instance_valid(joystick):
		return
	var scale := float(GameState.get_setting(&"joystick_scale", 1.0))
	var diameter := 180.0 * scale
	var margin := 24.0
	joystick.custom_minimum_size = Vector2(diameter, diameter)
	joystick.deadzone = float(GameState.get_setting(&"joystick_deadzone", 0.12))
	var handedness := String(GameState.get_setting(&"handedness", "left"))
	if handedness == "right":
		joystick.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_set_offsets(joystick, -margin - diameter, -30.0 - diameter, -margin, -30.0)
		_layout_action_buttons(Control.PRESET_BOTTOM_LEFT, [14.0, 182.0, 350.0])
	else:
		joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_set_offsets(joystick, margin, -30.0 - diameter, margin + diameter, -30.0)
		_layout_action_buttons(Control.PRESET_BOTTOM_RIGHT, [-500.0, -332.0, -164.0])
	var show_buttons := bool(GameState.get_setting(&"show_test_buttons", true))
	_left_button.visible = show_buttons
	_right_button.visible = show_buttons
	_clench_button.visible = show_buttons


func _layout_action_buttons(anchor_preset: Control.LayoutPreset, left_offsets: Array) -> void:
	var buttons: Array[Button] = [_left_button, _right_button, _clench_button]
	for index in range(buttons.size()):
		buttons[index].set_anchors_preset(anchor_preset)
		var left := float(left_offsets[index])
		_set_offsets(buttons[index], left, -112.0, left + 150.0, -24.0)


func _on_bci_classification_received(action_name: String, _class_id: int, confidence: float, _capture_start: int, _capture_end: int, _result_msec: int, _event_id: String, _source: String) -> void:
	_bci_result_text = "识别成功：%s（%d%%）" % [_bci_action_display_name(action_name), int(round(confidence * 100.0))]
	_bci_result_until_msec = Time.get_ticks_msec() + 650


func _on_bci_classification_rejected(_action_name: String, _confidence: float, reason: String) -> void:
	_bci_result_text = "本次输入未触发：%s" % reason
	_bci_result_until_msec = Time.get_ticks_msec() + 900


func _update_bci_status() -> void:
	if not is_instance_valid(_bci_status_label):
		return
	if Time.get_ticks_msec() < _bci_result_until_msec:
		_bci_status_label.text = _bci_result_text
		_bci_status_label.add_theme_color_override("font_color", Color("#a6f7c8") if _bci_result_text.begins_with("识别成功") else Color("#ffb3a7"))
		return
	_bci_status_label.text = ""


func _bci_action_display_name(action_name: String) -> String:
	match action_name:
		"look_left": return "左看"
		"look_right": return "右看"
		"clench": return "咬牙"
	return "静息"


func _apply_persistent_stats(restore_health: bool) -> void:
	if not is_instance_valid(player):
		return
	player.apply_persistent_stats(GameState.get_max_health(), GameState.get_move_speed(), restore_health)


func _on_workbench_closed() -> void:
	_show_message("已离开工作台，所有购买均已保存。", 1.8)


func _on_workbench_action_message(text_value: String) -> void:
	_show_message(text_value, 1.5)


func _on_player_died() -> void:
	_show_message("魔法师倒下了……正在返回初始房间。", 2.0)
	await get_tree().create_timer(player.get_death_animation_duration(), false).timeout
	_enter_hub("你已在初始房间复活，生命已经回满。")


func _reset_combat_state() -> void:
	_attack_timer = 0.35
	_skill_one_cooldown = 0.0
	_skill_two_cooldown = 0.0
	_skill_two_active = 0.0
	_skill_three_cooldown = 0.0
	_skill_three_active = 0.0
	player.attack_speed_multiplier = 1.0
	player.set_invulnerable(false)


func _clear_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("room_enemies"):
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	for effect in get_tree().get_nodes_in_group("combat_effects"):
		if is_instance_valid(effect):
			effect.queue_free()


func _clear_damage_numbers() -> void:
	for number in get_tree().get_nodes_in_group("damage_numbers"):
		if is_instance_valid(number):
			number.queue_free()


func _clear_chest() -> void:
	if is_instance_valid(chest):
		chest.queue_free()
	chest = null


func _collect_remaining_coins() -> void:
	var totals := _pending_collected_currencies.duplicate()
	for coin in _coins:
		if not is_instance_valid(coin):
			continue
		if totals.has(coin.currency):
			totals[coin.currency] += coin.amount
		coin.queue_free()
	_coins.clear()
	_pending_collected_currencies = {"silver": 0, "gold": 0, "diamond": 0}
	GameState.add_currencies(totals)


func _clear_currency_pickups() -> void:
	for pickup in _coins:
		if is_instance_valid(pickup):
			pickup.queue_free()
	_coins.clear()
	_pending_collected_currencies = {"silver": 0, "gold": 0, "diamond": 0}


func _workbench_position() -> Vector2:
	return room_visual.workbench_position() if is_instance_valid(room_visual) else Vector2(room_rect.get_center().x - 120.0, room_rect.get_center().y)


func _right_door_position() -> Vector2:
	return room_visual.right_door_position() if is_instance_valid(room_visual) else Vector2(room_rect.end.x - 20.0, room_rect.get_center().y)


func _refresh_room_visual() -> void:
	if is_instance_valid(room_visual):
		room_visual.configure(room_rect, room_mode == RoomMode.HUB, room_mode == RoomMode.HUB or room_cleared)


func _update_hud() -> void:
	if not is_instance_valid(player):
		return
	_health_label.text = "生命  %.1f / %.1f" % [player.health, player.max_health]
	_room_label.text = "初始房间" if room_mode == RoomMode.HUB else "战斗房间  %d" % room_number
	_currency_label.text = "银 %d    金 %d    钻石 %d" % [
		GameState.get_currency(&"silver"),
		GameState.get_currency(&"gold"),
		GameState.get_currency(&"diamond"),
	]
	var left_skill := GameState.get_equipped_skill(&"left")
	var right_skill := GameState.get_equipped_skill(&"right")
	_left_button.text = "左看 / Q\n%s%s" % [GameState.skill_display_name(left_skill), _skill_status_text(left_skill)]
	_right_button.text = "右看 / E\n%s%s" % [GameState.skill_display_name(right_skill), _skill_status_text(right_skill)]


func _skill_status_text(skill_id: StringName) -> String:
	match skill_id:
		&"skill_1":
			return "  %.1fs" % _skill_one_cooldown if _skill_one_cooldown > 0.0 else ""
		&"skill_2":
			if _skill_two_active > 0.0:
				return "  无敌%.1fs" % _skill_two_active
			return "  %.1fs" % _skill_two_cooldown if _skill_two_cooldown > 0.0 else ""
		&"skill_3":
			if _skill_three_active > 0.0:
				return "  强化%.1fs" % _skill_three_active
			return "  %.1fs" % _skill_three_cooldown if _skill_three_cooldown > 0.0 else ""
	return ""


func _show_message(text_value: String, duration: float) -> void:
	_message_label.text = text_value
	var token := Time.get_ticks_msec()
	_message_label.set_meta("message_token", token)
	_clear_message_later(token, duration)


func _clear_message_later(token: int, duration: float) -> void:
	await get_tree().create_timer(duration, false).timeout
	if is_instance_valid(_message_label) and _message_label.get_meta("message_token", -1) == token:
		_message_label.text = ""


func _show_pause_menu() -> void:
	if is_instance_valid(_workbench_menu) and _workbench_menu.visible:
		_workbench_menu.close_menu()
	get_tree().paused = true
	_pause_overlay.visible = true
	_release_ui_focus()
	_set_pause_nav_index(0)


func _toggle_pause_menu() -> void:
	if is_instance_valid(_headset_device_menu) and _headset_device_menu.visible:
		_headset_device_menu.close_menu()
		return
	if is_instance_valid(_accessibility_menu) and _accessibility_menu.visible:
		_accessibility_menu.close_menu()
		return
	if is_instance_valid(_workbench_menu) and _workbench_menu.visible:
		_workbench_menu.close_menu()
		return
	if _pause_overlay.visible:
		_hide_pause_menu()
	else:
		_show_pause_menu()


func _hide_pause_menu() -> void:
	if is_instance_valid(_headset_device_menu):
		_headset_device_menu.visible = false
		HeadsetBridge.set_native_command_delivery_enabled(true)
	if is_instance_valid(_accessibility_menu):
		_accessibility_menu.visible = false
	get_tree().paused = false
	_pause_overlay.visible = false


func _show_accessibility_menu() -> void:
	if is_instance_valid(_accessibility_menu):
		get_tree().paused = true
		_pause_overlay.visible = true
		_release_ui_focus()
		_accessibility_menu.open_menu()


func _on_accessibility_menu_closed() -> void:
	if is_instance_valid(_pause_overlay) and _pause_overlay.visible:
		get_tree().paused = true
		_release_ui_focus()
		_set_pause_nav_index(_pause_nav_index)


func _show_headset_device_menu() -> void:
	if not is_instance_valid(_headset_device_menu):
		return
	get_tree().paused = true
	_pause_overlay.visible = true
	_accessibility_menu.visible = false
	_release_ui_focus()
	_headset_device_menu.open_menu()


func _on_headset_device_menu_closed() -> void:
	if not is_instance_valid(_pause_overlay) or not _pause_overlay.visible:
		return
	get_tree().paused = true
	_release_ui_focus()
	if is_instance_valid(_accessibility_menu):
		_accessibility_menu.open_menu(false)


func _release_ui_focus() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()


func _return_home_from_pause() -> void:
	_hide_pause_menu()
	_enter_hub("已从暂停菜单返回初始房间。")


func _on_viewport_size_changed() -> void:
	var size := get_viewport_rect().size
	room_rect = Rect2(78.0, 92.0, maxf(760.0, size.x - 156.0), maxf(400.0, size.y - 184.0))
	if is_instance_valid(player):
		player.room_bounds = room_rect
	_apply_safe_area()
	_refresh_room_visual()
	queue_redraw()
