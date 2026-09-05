extends Node2D

enum RoomMode { HUB, COMBAT }

const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")
const ENEMY_SCENE := preload("res://scenes/entities/enemy.tscn")
const DARK_MAGE_ENEMY_SCENE := preload("res://scenes/entities/dark_mage_enemy.tscn")
const SKELETON_ARCHER_ENEMY_SCENE := preload("res://scenes/entities/skeleton_archer_enemy.tscn")
const MAGMA_ENEMY_SCENE := preload("res://scenes/entities/magma_enemy.tscn")
const POISONER_ENEMY_SCENE := preload("res://scenes/entities/poisoner_enemy.tscn")
const DARK_TURRET_ENEMY_SCENE := preload("res://scenes/entities/dark_turret_enemy.tscn")
const JOYSTICK_SCRIPT := preload("res://scripts/ui/virtual_joystick.gd")
const WORKBENCH_MENU_SCRIPT := preload("res://scripts/ui/workbench_menu.gd")
const SKILL_TERMINAL_MENU_SCRIPT := preload("res://scripts/ui/skill_terminal_menu.gd")
const ACCESSIBILITY_MENU_SCRIPT := preload("res://scripts/ui/accessibility_menu.gd")
const PARCHMENT_UI_STYLE := preload("res://scripts/ui/parchment_ui_style.gd")
const COOLDOWN_ACTION_BUTTON_SCRIPT := preload("res://scripts/ui/cooldown_action_button.gd")
const OFFSCREEN_INDICATOR_SCRIPT := preload("res://scripts/ui/offscreen_indicator_layer.gd")
const INTRODUCTION_MENU_SCRIPT := preload("res://scripts/ui/game_introduction_menu.gd")
const HANGING_ROOM_SIGN_SCRIPT := preload("res://scripts/ui/hanging_room_sign.gd")
const CHEST_SCENE := preload("res://scenes/entities/chest.tscn")
const DAMAGE_NUMBER_SCENE := preload("res://scenes/effects/damage_number.tscn")
const LASER_EFFECT_SCENE := preload("res://scenes/effects/laser_effect.tscn")
const PLAYER_WEAPON_PROJECTILE_SCENE := preload("res://scenes/effects/player_weapon_projectile.tscn")
const COLLISION_HIT_TEST := preload("res://scripts/utils/collision_shape_hit_test.gd")
const PRISM_BEAM_EFFECT_SCENE := preload("res://scenes/effects/prism_beam_effect.tscn")
const THUNDER_EFFECT_SCENE := preload("res://scenes/effects/thunder_effect.tscn")
const CURRENCY_PICKUP_SCENE := preload("res://scenes/entities/currency_pickup.tscn")
const WEAPON_PICKUP_SCENE := preload("res://scenes/entities/weapon_pickup.tscn")
const HEALTH_POTION_SCENE := preload("res://scenes/entities/health_potion.tscn")
const SKILL_COMPANION_SCENE := preload("res://scenes/entities/skill_companion.tscn")
const ROOM_PORTAL_SCENE := preload("res://scenes/world/room_portal.tscn")
const ENEMY_SPAWN_MARKER_SCENE := preload("res://scenes/effects/enemy_spawn_marker.tscn")
const FAMILIAR_SCENE := preload("res://scenes/effects/weapon_familiar.tscn")
const METEOR_MARKER_SCENE := preload("res://scenes/effects/meteor_marker.tscn")
const ROOM_VISUAL_SCENE := preload("res://scenes/world/graybox_room.tscn")
const CURRENCY_HUD_TEXTURE := preload("res://assets/props/currency_pickups_sheet.png")
const DEFAULT_ENEMY_ARCHETYPE := preload("res://data/enemies/graybox_slime.tres")
const DEFAULT_ROOM_RULES := preload("res://data/rooms/default_room_rules.tres")
const SKILL_ONE_COOLDOWN := 12.0
const SKILL_THREE_COOLDOWN := 10.0
const BLOODLUST_DURATION := 5.0
const BLOODLUST_COOLDOWN := 20.0
const COMPANION_COOLDOWN := 15.0
const HARDEN_DURATION := 8.0
const HARDEN_COOLDOWN := 12.0
const INTERACTION_DISTANCE := 92.0
const NORMAL_WEAPON_DROP_CHANCE := 0.02
const ELITE_WEAPON_DROP_CHANCE := 0.10
const CHEST_WEAPON_DROP_CHANCE := 0.20
const CHEST_HEALTH_POTION_CHANCE := 0.25
const ELITE_PORTAL_CHANCE := 0.05
const ELITE_CHANCE_PER_ROOM := 0.03
const MAX_ELITE_CHANCE := 0.40
const ELITE_SILVER_DROP_RANGE := Vector2i(3, 5)
const ELITE_GOLD_DROP_RANGE := Vector2i(1, 1)
const ELITE_DIAMOND_DROP_RANGE := Vector2i(2, 3)
const WAVE_TELEGRAPH_DURATION := 0.5
const FAMILIAR_REFRESH_INTERVAL := 20.0
const ATTACK_RANGE_SCREEN_FACTOR := 1.08
const MINIMUM_ATTACK_RANGE := 480.0
const HUB_ROOM_SIZE := 900.0
const COMBAT_ROOM_SIZES := [1200.0, 1400.0, 1600.0]
const ROOM_WORLD_CENTER := Vector2(640.0, 360.0)

var room_mode := RoomMode.HUB
var room_number := 0
var room_rect := Rect2(80.0, 100.0, 1120.0, 520.0)
var player: GrayboxPlayer
var enemies: Array[GrayboxEnemy] = []
var room_visual: Node2D
var room_obstacles: Array[Rect2] = []
var joystick: GrayboxJoystick
var chest: Variant
var portal: RoomPortal
var elite_portal: RoomPortal
var health_potion: HealthPotion
var room_cleared := false
var _room_has_chest := false
var _room_has_elite := false
var _force_next_chest := false
var _force_next_elite := false
var _force_next_elite_portal := false
var _force_chest_potion := false
var _force_chest_loot := false
var _elite_challenge_active := false
var _elite_challenge_return_room := 1
var _camera: Camera2D
var _room_rng := RandomNumberGenerator.new()
var _run_seed := 0
var _total_waves := 0
var _current_wave := 0
var _pending_wave_number := 0
var _wave_spawn_timer := 0.0
var _wave_transitioning := false
var _portal_transitioning := false
var _pending_wave_spawns: Array[Dictionary] = []
var _spawn_markers: Array[EnemySpawnMarker] = []

var _attack_timer := 0.35
var _skill_one_cooldown := 0.0
var _skill_three_cooldown := 0.0
var _skill_three_active := 0.0
var _bloodlust_cooldown := 0.0
var _bloodlust_active := 0.0
var _companion_cooldown := 0.0
var skill_companion: SkillCompanion
var _teleport_cooldown := 0.0
var _harden_cooldown := 0.0
var _harden_active := 0.0
var _beam_timer := 0.0
var _beam_start := Vector2.ZERO
var _beam_end := Vector2.ZERO
var _coins: Array[Node] = []
var _pending_collected_currencies := {"silver": 0, "gold": 0, "diamond": 0}
var current_weapon: Dictionary = {}
var _weapon_pickups: Array[WeaponPickup] = []
var _familiars: Array[WeaponFamiliar] = []
var _familiar_orbit_elapsed := 0.0
var _familiar_refresh_timer := FAMILIAR_REFRESH_INTERVAL

var _health_bar: ProgressBar
var _health_label: Label
var _temporary_health_label: Label
var _room_sign: HangingRoomSign
var _currency_hud: HBoxContainer
var _currency_value_labels: Dictionary = {}
var _weapon_icon: TextureRect
var _weapon_name_label: Label
var _displayed_weapon_texture_path := ""
var _prompt_label: Label
var _message_label: Label
var _bci_status_label: Label
var _message_panel: Panel
var _left_button: CooldownActionButton
var _right_button: CooldownActionButton
var _clench_button: CooldownActionButton
var _pause_overlay: ColorRect
var _workbench_menu: Variant
var _skill_terminal_menu: Variant
var _accessibility_menu: Variant
var _introduction_menu: GameIntroductionMenu
var _reset_confirm_until_msec := 0
var _force_elite_portal_button: Button
var _debug_weapon_button: Button
var _debug_weapon_index := 0
var _ui_root: Control
var _safe_ui_root: Control
var _offscreen_indicator_layer: OffscreenIndicatorLayer
var _pause_nav_buttons: Array[Button] = []
var _pause_nav_index := 0
var _bci_result_text := ""
var _bci_result_until_msec := 0
var _bci_result_color := Color("#8deeff")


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
	_create_camera()
	_create_ui()
	_apply_persistent_stats(true)
	_on_viewport_size_changed()
	_run_seed = int(Time.get_ticks_usec()) ^ int(randi())
	_enter_hub("欢迎回来。靠近右侧传送门并咬牙开始。")
	if GameState.needs_onboarding() and not GameState.is_test_mode():
		call_deferred("_show_first_run_introduction")
	queue_redraw()


func _process(delta: float) -> void:
	_update_bci_status()
	_update_offscreen_indicators()
	if (is_instance_valid(_workbench_menu) and _workbench_menu.visible) or (is_instance_valid(_skill_terminal_menu) and _skill_terminal_menu.visible):
		player.movement_input = Vector2.ZERO
		_update_hud()
		return

	_update_player_movement()
	_update_timers(delta)
	_update_wave_sequence(delta)
	_update_enemy_combat_targets()
	_update_weapon_pickups()
	_update_familiars(delta)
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
	player.temporary_health_changed.connect(_on_player_temporary_health_changed)
	player.temporary_health_depleted.connect(_on_player_temporary_health_depleted)
	player.died.connect(_on_player_died)
	player.set_damage_guard(_try_absorb_damage_with_familiar)


func _create_camera() -> void:
	_camera = player.get_node_or_null("FollowCamera") as Camera2D
	if _camera == null:
		_camera = Camera2D.new()
		_camera.name = "FollowCamera"
		player.add_child(_camera)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 6.5
	_camera.zoom = Vector2.ONE * 1.12
	_camera.make_current()


func _create_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hud_theme := Theme.new()
	hud_theme.default_font = PARCHMENT_UI_STYLE.MENU_FONT
	_ui_root.theme = hud_theme
	layer.add_child(_ui_root)
	_safe_ui_root = Control.new()
	_safe_ui_root.name = "SafeArea"
	_safe_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_safe_ui_root)
	# 方向标记位于常规HUD之上，避免被轮盘和技能按钮完全遮住；暂停与菜单仍会覆盖它。
	_offscreen_indicator_layer = OFFSCREEN_INDICATOR_SCRIPT.new() as OffscreenIndicatorLayer
	_offscreen_indicator_layer.name = "OffscreenIndicators"
	_ui_root.add_child(_offscreen_indicator_layer)

	_health_bar = ProgressBar.new()
	_health_bar.name = "PlayerHealthBar"
	_health_bar.position = Vector2(28.0, 18.0)
	_health_bar.size = Vector2(350.0, 38.0)
	_health_bar.show_percentage = false
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_bar.add_theme_stylebox_override("background", _health_bar_style(Color("#0b1018"), Color("#8c754d"), 3))
	_health_bar.add_theme_stylebox_override("fill", _health_bar_style(Color("#bd2434"), Color("#ff6a61"), 2))
	_safe_ui_root.add_child(_health_bar)
	_health_label = _make_label(_health_bar, Vector2.ZERO, _health_bar.size, 23)
	_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_temporary_health_label = _make_label(_safe_ui_root, Vector2(388.0, 18.0), Vector2(150.0, 38.0), 20)
	_temporary_health_label.add_theme_color_override("font_color", Color("#9edfff"))

	var weapon_panel := Panel.new()
	weapon_panel.name = "WeaponHUDPanel"
	weapon_panel.position = Vector2(24.0, 66.0)
	weapon_panel.size = Vector2(300.0, 118.0)
	weapon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_panel.add_theme_stylebox_override("panel", _hud_panel_style())
	_safe_ui_root.add_child(weapon_panel)
	_weapon_name_label = _make_label(weapon_panel, Vector2(10.0, 5.0), Vector2(280.0, 34.0), 21)
	_weapon_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_weapon_icon = TextureRect.new()
	_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 法杖素材以竖直方向绘制。HUD中旋转九十度横放，中心位置保持固定。
	_weapon_icon.position = Vector2(121.0, -24.0)
	_weapon_icon.size = Vector2(58.0, 190.0)
	_weapon_icon.pivot_offset = _weapon_icon.size * 0.5
	_weapon_icon.rotation = -PI * 0.5
	_weapon_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_panel.add_child(_weapon_icon)
	_room_sign = HANGING_ROOM_SIGN_SCRIPT.new() as HangingRoomSign
	_room_sign.name = "RoomHangingSign"
	_room_sign.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_set_offsets(_room_sign, -180.0, 0.0, 180.0, 76.0)
	_safe_ui_root.add_child(_room_sign)
	_create_currency_hud(_safe_ui_root)

	var pause_button := Button.new()
	pause_button.text = "设置 / 暂停"
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(pause_button, -150.0, 14.0, -18.0, 62.0)
	pause_button.add_theme_font_size_override("font_size", 20)
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.pressed.connect(_show_pause_menu)
	_safe_ui_root.add_child(pause_button)

	_message_panel = Panel.new()
	_message_panel.name = "PlayerInformationPanel"
	_message_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# 与左侧法杖框保持相同宽度，向下加高以容纳多行提示而不遮挡过多视野。
	_set_offsets(_message_panel, -318.0, 66.0, -18.0, 276.0)
	_message_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_panel.add_theme_stylebox_override("panel", _information_panel_style())
	_safe_ui_root.add_child(_message_panel)
	_message_label = _make_label(_message_panel, Vector2(14.0, 8.0), Vector2(272.0, 72.0), 18)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.add_theme_color_override("font_color", Color("#ffe28a"))
	_prompt_label = _make_label(_message_panel, Vector2(14.0, 82.0), Vector2(272.0, 92.0), 18)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_label.add_theme_color_override("font_color", Color("#c9f3ff"))
	_bci_status_label = _make_label(_message_panel, Vector2(14.0, 180.0), Vector2(272.0, 22.0), 14)
	_bci_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bci_status_label.add_theme_color_override("font_color", Color("#8deeff"))

	joystick = GrayboxJoystick.new()
	joystick.name = "FloatingJoystick"
	joystick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_ui_root.add_child(joystick)
	# 全屏触摸接收层放在HUD绘制顺序下方，让暂停和动作按钮优先接收点击。
	_safe_ui_root.move_child(joystick, 0)

	_left_button = _make_action_button(_safe_ui_root, "【左看】闪电\n冷却完毕", Vector2(-526.0, -140.0), 0, Color("#63dfff"))
	_left_button.pressed.connect(func(): InputRouter.submit_test_action(InputRouter.ActionType.LOOK_LEFT, "tablet_button"))
	_right_button = _make_action_button(_safe_ui_root, "【右看】狂暴\n冷却完毕", Vector2(-352.0, -140.0), 2, Color("#dd72ff"))
	_right_button.pressed.connect(func(): InputRouter.submit_test_action(InputRouter.ActionType.LOOK_RIGHT, "tablet_button"))
	_clench_button = _make_action_button(_safe_ui_root, "【咬牙】\n交互", Vector2(-178.0, -140.0), 1, Color("#ffc45c"))
	_clench_button.pressed.connect(func(): InputRouter.submit_test_action(InputRouter.ActionType.CLENCH, "tablet_button"))

	_create_pause_overlay(_ui_root)
	_workbench_menu = WORKBENCH_MENU_SCRIPT.new()
	_workbench_menu.menu_closed.connect(_on_workbench_closed)
	_workbench_menu.action_message.connect(_on_workbench_action_message)
	_ui_root.add_child(_workbench_menu)
	_skill_terminal_menu = SKILL_TERMINAL_MENU_SCRIPT.new()
	_skill_terminal_menu.menu_closed.connect(_on_skill_terminal_closed)
	_skill_terminal_menu.action_message.connect(_on_skill_terminal_action_message)
	_ui_root.add_child(_skill_terminal_menu)
	_accessibility_menu = ACCESSIBILITY_MENU_SCRIPT.new()
	_accessibility_menu.menu_closed.connect(_on_accessibility_menu_closed)
	_ui_root.add_child(_accessibility_menu)
	_introduction_menu = INTRODUCTION_MENU_SCRIPT.new() as GameIntroductionMenu
	_introduction_menu.introduction_completed.connect(_on_introduction_completed)
	_introduction_menu.menu_closed.connect(_on_introduction_closed)
	_ui_root.add_child(_introduction_menu)
	_apply_safe_area()
	_apply_accessibility_settings()


func _make_label(parent: Control, position_value: Vector2, size_value: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = position_value
	label.size = size_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0.015, 0.025, 0.055, 0.92))
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _create_currency_hud(parent: Control) -> void:
	_currency_hud = HBoxContainer.new()
	_currency_hud.name = "CurrencyHUD"
	_currency_hud.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_set_offsets(_currency_hud, -438.0, 14.0, -168.0, 62.0)
	_currency_hud.alignment = BoxContainer.ALIGNMENT_END
	_currency_hud.add_theme_constant_override("separation", 10)
	_currency_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_currency_hud)
	_currency_value_labels.clear()
	var cell_size := CURRENCY_HUD_TEXTURE.get_size() / Vector2(3.0, 1.0)
	var specs: Array[Dictionary] = [
		{"id": &"silver", "index": 0, "tooltip": "银币"},
		{"id": &"gold", "index": 1, "tooltip": "金币"},
		{"id": &"diamond", "index": 2, "tooltip": "钻石"},
	]
	for spec in specs:
		var currency_id := StringName(spec.get("id", &"silver"))
		var item := HBoxContainer.new()
		item.name = "%sCurrency" % String(currency_id).capitalize()
		item.custom_minimum_size = Vector2(80.0, 44.0)
		item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_theme_constant_override("separation", 2)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_currency_hud.add_child(item)

		var icon_texture := AtlasTexture.new()
		icon_texture.atlas = CURRENCY_HUD_TEXTURE
		icon_texture.region = Rect2(Vector2(float(spec.get("index", 0)) * cell_size.x, 0.0), cell_size)
		var icon := TextureRect.new()
		icon.name = "%sIcon" % String(currency_id).capitalize()
		icon.texture = icon_texture
		icon.custom_minimum_size = Vector2(30.0, 30.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.tooltip_text = String(spec.get("tooltip", ""))
		item.add_child(icon)

		var value_label := Label.new()
		value_label.name = "%sValue" % String(currency_id).capitalize()
		value_label.custom_minimum_size = Vector2(48.0, 40.0)
		value_label.add_theme_font_size_override("font_size", 23)
		value_label.add_theme_color_override("font_outline_color", Color(0.015, 0.025, 0.055, 0.92))
		value_label.add_theme_constant_override("outline_size", 3)
		value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(value_label)
		_currency_value_labels[currency_id] = value_label


func _make_action_button(parent: Control, text_value: String, position_value: Vector2, frame_index: int, accent_color: Color) -> CooldownActionButton:
	var button := COOLDOWN_ACTION_BUTTON_SCRIPT.new() as CooldownActionButton
	button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_set_offsets(button, position_value.x, position_value.y, position_value.x + 164.0, position_value.y + 118.0)
	parent.add_child(button)
	button.configure_skin(frame_index, accent_color)
	button.set_display_text(text_value)
	return button


func _health_bar_style(background: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(11)
	style.anti_aliasing = false
	return style


func _hud_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.045, 0.085, 0.60)
	style.border_color = Color("#8d6d38")
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0.0, 3.0)
	return style


func _information_panel_style() -> StyleBoxFlat:
	var style := _hud_panel_style()
	style.bg_color = Color(0.025, 0.038, 0.065, 0.60)
	style.border_color = Color("#d1a04d")
	style.set_corner_radius_all(11)
	return style


func _create_pause_overlay(parent: Control) -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.color = Color.TRANSPARENT
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_overlay.visible = false
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(_pause_overlay)
	PARCHMENT_UI_STYLE.add_menu_background(_pause_overlay)

	var title := Label.new()
	title.text = "游戏已暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(title, -230.0, -276.0, 230.0, -226.0)
	PARCHMENT_UI_STYLE.style_label(title, &"title")
	_pause_overlay.add_child(title)

	var note := Label.new()
	note.text = "开发测试工具：可直接增加货币以检验成长法阵"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 19)
	note.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(note, -340.0, -226.0, 340.0, -190.0)
	PARCHMENT_UI_STYLE.style_label(note, &"muted")
	_pause_overlay.add_child(note)

	var add_silver := _make_pause_button("+10000 银币", Vector4(-330.0, -176.0, -120.0, -130.0))
	add_silver.pressed.connect(func(): GameState.add_currency(&"silver", 10000))
	var add_gold := _make_pause_button("+10000 金币", Vector4(-105.0, -176.0, 105.0, -130.0))
	add_gold.pressed.connect(func(): GameState.add_currency(&"gold", 10000))
	var add_diamond := _make_pause_button("+100 钻石", Vector4(120.0, -176.0, 330.0, -130.0))
	add_diamond.pressed.connect(func(): GameState.add_currency(&"diamond", 100))

	_force_elite_portal_button = _make_pause_button("下关：随机精英门", Vector4(-215.0, -118.0, -5.0, -72.0))
	_force_elite_portal_button.pressed.connect(_toggle_force_elite_portal)
	_debug_weapon_button = _make_pause_button("测试：辉石 A", Vector4(5.0, -118.0, 215.0, -72.0))
	_debug_weapon_button.pressed.connect(_spawn_debug_weapon)
	for debug_button in [_force_elite_portal_button, _debug_weapon_button]:
		debug_button.add_theme_font_size_override("font_size", 17)

	var resume := _make_pause_button("继续游戏", Vector4(-150.0, -58.0, 150.0, -12.0))
	resume.add_theme_font_size_override("font_size", 24)
	resume.pressed.connect(_hide_pause_menu)
	_register_pause_nav_button(resume)

	var accessibility := _make_pause_button("游戏设置", Vector4(-150.0, -4.0, 150.0, 42.0))
	accessibility.add_theme_font_size_override("font_size", 23)
	accessibility.pressed.connect(_show_accessibility_menu)
	_register_pause_nav_button(accessibility)

	var home := _make_pause_button("返回初始房间", Vector4(-150.0, 50.0, 150.0, 96.0))
	home.add_theme_font_size_override("font_size", 24)
	home.pressed.connect(_return_home_from_pause)
	_register_pause_nav_button(home)

	var reset_save := _make_pause_button("重置永久存档", Vector4(-150.0, 104.0, 150.0, 150.0))
	reset_save.pressed.connect(func(): _request_reset_save(reset_save))
	_register_pause_nav_button(reset_save)

	var exit_host := _make_pause_button("退出游戏", Vector4(-150.0, 158.0, 150.0, 204.0))
	exit_host.pressed.connect(_exit_to_host)
	_register_pause_nav_button(exit_host)

	var previous_hint := _make_pause_button("【左看】\n上一个", Vector4(-420.0, 226.0, -150.0, 296.0))
	previous_hint.pressed.connect(func(): _navigate_pause_menu(-1))
	var confirm_hint := _make_pause_button("【咬牙】\n执行", Vector4(-135.0, 226.0, 135.0, 296.0))
	confirm_hint.pressed.connect(_confirm_pause_selection)
	var next_hint := _make_pause_button("【右看】\n下一个", Vector4(150.0, 226.0, 420.0, 296.0))
	next_hint.pressed.connect(func(): _navigate_pause_menu(1))


func _make_pause_button(text_value: String, offsets: Vector4) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 21)
	button.focus_mode = Control.FOCUS_NONE
	button.set_anchors_preset(Control.PRESET_CENTER)
	_set_offsets(button, offsets.x, offsets.y, offsets.z, offsets.w)
	PARCHMENT_UI_STYLE.style_button(button)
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
		PARCHMENT_UI_STYLE.style_button(button, selected)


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
		_show_first_run_introduction()
	else:
		_reset_confirm_until_msec = now + 4000
		button.text = "再次点击确认重置"


func _toggle_force_elite_portal() -> void:
	_force_next_elite_portal = not _force_next_elite_portal
	_update_force_button_text()


func _spawn_debug_weapon() -> void:
	if room_mode != RoomMode.COMBAT:
		_show_message("请先进入战斗房，再使用测试法杖掉落按钮。", 1.8)
		return
	var weapon_id: StringName = WeaponCatalog.WEAPON_IDS[_debug_weapon_index]
	_spawn_weapon_drop(&"elite", player.global_position + Vector2(82.0, 0.0), WeaponCatalog.make_weapon(weapon_id, &"A"))
	_debug_weapon_index = (_debug_weapon_index + 1) % WeaponCatalog.WEAPON_IDS.size()
	var next_weapon: Dictionary = WeaponCatalog.make_weapon(WeaponCatalog.WEAPON_IDS[_debug_weapon_index], &"A")
	_debug_weapon_button.text = "测试：%s A" % String(next_weapon.get("name", "法杖"))
	_show_message("已生成测试法杖；清理全部怪物后靠近并咬牙切换。", 2.2)


func _update_force_button_text() -> void:
	if is_instance_valid(_force_elite_portal_button):
		_force_elite_portal_button.text = "下关：强制精英门 ✓" if _force_next_elite_portal else "下关：随机精英门"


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
	if _bloodlust_active > 0.0:
		_bloodlust_active = maxf(0.0, _bloodlust_active - delta)
		if _bloodlust_active <= 0.0:
			_bloodlust_cooldown = BLOODLUST_COOLDOWN
			_show_message("嗜血结束，开始冷却。", 1.5)
	else:
		_bloodlust_cooldown = maxf(0.0, _bloodlust_cooldown - delta)
	if _skill_three_active > 0.0:
		_skill_three_active = maxf(0.0, _skill_three_active - delta)
		if _skill_three_active <= 0.0:
			player.attack_speed_multiplier = 1.0
			_skill_three_cooldown = SKILL_THREE_COOLDOWN
			_show_message("狂暴结束，开始冷却。", 1.5)
	else:
		_skill_three_cooldown = maxf(0.0, _skill_three_cooldown - delta)
	if not is_instance_valid(skill_companion):
		_companion_cooldown = maxf(0.0, _companion_cooldown - delta)
	_teleport_cooldown = maxf(0.0, _teleport_cooldown - delta)
	if _harden_active > 0.0:
		_harden_active = maxf(0.0, _harden_active - delta)
		if _harden_active <= 0.0:
			player.clear_temporary_health()
			_harden_cooldown = HARDEN_COOLDOWN
			_show_message("硬化结束，开始冷却。", 1.5)
	else:
		_harden_cooldown = maxf(0.0, _harden_cooldown - delta)
	_beam_timer = maxf(0.0, _beam_timer - delta)
	if _beam_timer > 0.0:
		queue_redraw()
	_sync_player_buff_visuals()


func _update_auto_attack(delta: float) -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		return
	if StringName(current_weapon.get("style", &"beam")) == &"summon":
		return
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return

	var target := _nearest_enemy()
	if not is_instance_valid(target):
		return
	_fire_current_weapon(target)
	_attack_timer = float(current_weapon.get("interval", 0.9)) / player.attack_speed_multiplier
	queue_redraw()


func _get_attack_range() -> float:
	var camera_zoom := 1.0
	if is_instance_valid(_camera):
		camera_zoom = maxf(0.01, _camera.zoom.x)
	var half_visible_width := get_viewport_rect().size.x * 0.5 / camera_zoom
	return maxf(MINIMUM_ATTACK_RANGE, half_visible_width * ATTACK_RANGE_SCREEN_FACTOR)


func _get_current_weapon_attack_range() -> float:
	var attack_range := _get_attack_range()
	# 霰弹法杖保留自身“短射程、近距离高覆盖”的特性；其他法杖使用统一视野射程。
	if current_weapon.has("range"):
		attack_range = minf(attack_range, float(current_weapon.get("range", attack_range)))
	return attack_range


func _get_safe_player_attack_origin() -> Vector2:
	var desired_tip := player.get_staff_tip_global_position()
	if not is_instance_valid(room_visual):
		return desired_tip
	var body_origin := player.global_position
	var collision_shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if is_instance_valid(collision_shape):
		body_origin = collision_shape.global_position
	var tip_offset := desired_tip - body_origin
	if tip_offset.length() <= 0.01:
		return body_origin
	var tip_direction := tip_offset.normalized()
	var wall_hit: Dictionary = room_visual.raycast_environment(body_origin, tip_direction, tip_offset.length(), 8.0)
	if bool(wall_hit.get("hit", false)):
		return Vector2(wall_hit.position) - tip_direction * 3.0
	if not room_visual.is_point_clear(desired_tip, 8.0):
		return body_origin
	return desired_tip


func _fire_current_weapon(target: GrayboxEnemy) -> void:
	var style := StringName(current_weapon.get("style", &"beam"))
	match style:
		&"frost":
			_fire_frost(target)
		&"fire_burst":
			_fire_burst(target)
		&"scatter":
			_fire_scatter(target)
		&"piercing":
			_fire_piercing(target)
		&"meteor":
			_fire_meteor(target)
		_:
			_fire_beam(target)


func _damage_roll(base_damage: float) -> Dictionary:
	var is_critical := randf() < GameState.get_crit_chance()
	var damage := GameState.apply_damage_bonus(base_damage)
	if is_critical:
		damage *= GameState.get_crit_damage()
	return {"damage": damage, "critical": is_critical}


func _fire_beam(target: GrayboxEnemy) -> void:
	var roll := _damage_roll(float(current_weapon.get("damage", 5.0)))
	_beam_start = _get_safe_player_attack_origin()
	if not _has_line_of_sight(_beam_start, target.global_position):
		return
	_beam_end = target.global_position
	_spawn_laser_effect(_beam_start, _beam_end, Color("#b8eaff"))
	target.take_damage(float(roll.damage), bool(roll.critical))


func _fire_frost(target: GrayboxEnemy) -> void:
	var roll := _damage_roll(float(current_weapon.get("damage", 4.0)))
	var start := _get_safe_player_attack_origin()
	if not _has_line_of_sight(start, target.global_position):
		return
	_spawn_laser_effect(start, target.global_position, Color("#75ddff"))
	target.take_damage(float(roll.damage), bool(roll.critical))
	if is_instance_valid(target):
		target.apply_frost(
			float(current_weapon.get("slow_multiplier", 0.78)),
			float(current_weapon.get("slow_duration", 2.0))
		)


func _fire_burst(target: GrayboxEnemy) -> void:
	var roll := _damage_roll(float(current_weapon.get("damage", 4.5)))
	var impact_position := target.global_position
	var start := _get_safe_player_attack_origin()
	if not _has_line_of_sight(start, impact_position):
		return
	_spawn_laser_effect(start, impact_position, Color("#ff8a4d"))
	target.take_damage(float(roll.damage), bool(roll.critical))
	var radius := float(current_weapon.get("splash_radius", 105.0))
	var burn_total := GameState.apply_damage_bonus(float(current_weapon.get("burn_damage", 3.0)))
	var burn_duration := float(current_weapon.get("burn_duration", 2.0))
	for enemy in enemies.duplicate():
		if is_instance_valid(enemy) and enemy.global_position.distance_to(impact_position) <= radius:
			enemy.apply_burn(burn_total, burn_duration)


func _fire_scatter(target: GrayboxEnemy) -> void:
	var start := _get_safe_player_attack_origin()
	var target_angle := (target.global_position - start).angle()
	var pellet_count := int(current_weapon.get("pellet_count", 3))
	var spread := deg_to_rad(float(current_weapon.get("spread_degrees", 24.0)))
	for index in range(pellet_count):
		var ratio := 0.5 if pellet_count <= 1 else float(index) / float(pellet_count - 1)
		var direction := Vector2.from_angle(target_angle + lerpf(-spread * 0.5, spread * 0.5, ratio))
		var roll := _damage_roll(float(current_weapon.get("damage", 2.2)))
		var projectile := PLAYER_WEAPON_PROJECTILE_SCENE.instantiate() as PlayerWeaponProjectile
		add_child(projectile)
		projectile.configure(
			start,
			direction,
			float(current_weapon.get("projectile_speed", 500.0)),
			float(roll.damage),
			bool(roll.critical),
			room_rect,
			room_visual
		)


func _fire_piercing(target: GrayboxEnemy) -> void:
	var start := _get_safe_player_attack_origin()
	var direction := (target.global_position - start).normalized()
	# 攻击范围只负责判断能否锁定目标。棱镜光束一旦发射，每一段都必须
	# 延伸到实际墙面或障碍物，再按稀有度继续完整反射，不能被锁敌距离裁短。
	var segments := _trace_bounce_segments(start, direction, int(current_weapon.get("bounces", 0)))
	var hit_ids := {}
	var beam_width := float(current_weapon.get("beam_width", 24.0))
	_spawn_prism_beam_effect(segments, beam_width)
	for segment in segments:
		var segment_start: Vector2 = segment[0]
		var segment_end: Vector2 = segment[1]
		for enemy in enemies.duplicate():
			if not is_instance_valid(enemy) or hit_ids.has(enemy.get_instance_id()):
				continue
			var beam_hit := COLLISION_HIT_TEST.intersect_node_segment(enemy, segment_start, segment_end, beam_width)
			# 光束视觉只需擦到敌人的实际碰撞体就应算命中，而不是要求敌人中心精确压在线上。
			if bool(beam_hit.get("hit", false)):
				var roll := _damage_roll(float(current_weapon.get("damage", 4.5)))
				enemy.take_damage(float(roll.damage), bool(roll.critical))
				hit_ids[enemy.get_instance_id()] = true


func _fire_meteor(target: GrayboxEnemy) -> void:
	var roll := _damage_roll(float(current_weapon.get("damage", 18.0)))
	var marker := METEOR_MARKER_SCENE.instantiate() as MeteorMarker
	marker.configure(
		target.global_position,
		float(current_weapon.get("impact_radius", 82.0)),
		float(current_weapon.get("impact_delay", 0.9)),
		_resolve_meteor.bind(float(roll.damage), bool(roll.critical))
	)
	marker.add_to_group("combat_effects")
	add_child(marker)


func _resolve_meteor(impact_position: Vector2, radius: float, damage: float, is_critical: bool) -> void:
	for enemy in enemies.duplicate():
		if is_instance_valid(enemy) and enemy.global_position.distance_to(impact_position) <= radius:
			enemy.take_damage(damage, is_critical)


func _first_enemy_on_ray(origin: Vector2, direction: Vector2, distance: float, width: float) -> GrayboxEnemy:
	var nearest: GrayboxEnemy
	var nearest_along := INF
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var offset := enemy.global_position - origin
		var along := offset.dot(direction)
		if along < 0.0 or along > distance:
			continue
		var perpendicular := absf(offset.cross(direction))
		if perpendicular <= width and along < nearest_along:
			nearest_along = along
			nearest = enemy
	return nearest


func _trace_bounce_segments(origin: Vector2, initial_direction: Vector2, bounce_count: int, total_distance_limit: float = INF) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var current := origin
	var direction := initial_direction.normalized()
	var remaining_distance := total_distance_limit
	for _index in range(bounce_count + 1):
		if remaining_distance <= 1.0:
			break
		var segment_limit := minf(room_rect.size.length() * 2.0, remaining_distance)
		var hit: Dictionary = room_visual.raycast_environment(current, direction, segment_limit, 8.0)
		if not bool(hit.get("hit", false)):
			result.append(PackedVector2Array([current, current + direction * segment_limit]))
			break
		var hit_position := Vector2(hit.position)
		result.append(PackedVector2Array([current, hit_position]))
		remaining_distance -= current.distance_to(hit_position)
		direction = direction.bounce(Vector2(hit.normal)).normalized()
		current = hit_position + direction * 2.0
		remaining_distance -= 2.0
	return result


func _spawn_laser_effect(start_position: Vector2, end_position: Vector2, tint: Color = Color.WHITE, thickness_scale: float = 1.0) -> void:
	var effect := LASER_EFFECT_SCENE.instantiate()
	effect.add_to_group("combat_effects")
	add_child(effect)
	effect.configure(start_position, end_position)
	effect.modulate = tint
	effect.scale.y *= thickness_scale


func _spawn_prism_beam_effect(segments: Array[PackedVector2Array], beam_width: float) -> void:
	if segments.is_empty():
		return
	var effect := PRISM_BEAM_EFFECT_SCENE.instantiate()
	effect.add_to_group("combat_effects")
	add_child(effect)
	effect.configure(segments, beam_width, WeaponCatalog.rarity_color(StringName(current_weapon.get("rarity", &"C"))))


func _update_familiars(delta: float) -> void:
	if not is_instance_valid(player) or StringName(current_weapon.get("style", &"")) != &"summon":
		return
	for index in range(_familiars.size() - 1, -1, -1):
		if not is_instance_valid(_familiars[index]) or not _familiars[index].is_available():
			_familiars.remove_at(index)
	_familiar_orbit_elapsed += delta
	var orbit_radius := float(current_weapon.get("orbit_radius", 54.0))
	for index in range(_familiars.size()):
		var familiar := _familiars[index]
		if not is_instance_valid(familiar):
			continue
		var angle := _familiar_orbit_elapsed * 1.7 + TAU * float(index) / float(_familiars.size())
		familiar.global_position = player.global_position + Vector2.from_angle(angle) * orbit_radius
	if room_mode != RoomMode.COMBAT or room_cleared:
		return
	_familiar_refresh_timer = maxf(0.0, _familiar_refresh_timer - delta)
	if _familiar_refresh_timer <= 0.0:
		_refill_familiars()
		_familiar_refresh_timer = FAMILIAR_REFRESH_INTERVAL
	if _familiars.is_empty() or enemies.is_empty():
		return
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return
	for familiar in _familiars:
		if not is_instance_valid(familiar):
			continue
		var target := _nearest_enemy_from(familiar.global_position, _get_attack_range())
		if not is_instance_valid(target):
			continue
		var roll := _damage_roll(float(current_weapon.get("damage", 2.8)))
		familiar.play_attack()
		_spawn_laser_effect(familiar.global_position, target.global_position, WeaponCatalog.rarity_color(StringName(current_weapon.get("rarity", &"C"))), 0.58)
		target.take_damage(float(roll.damage), bool(roll.critical))
	_attack_timer = float(current_weapon.get("interval", 1.05)) / player.attack_speed_multiplier


func _nearest_enemy_from(origin: Vector2, max_distance: float = INF) -> GrayboxEnemy:
	var nearest: GrayboxEnemy
	var nearest_distance := max_distance * max_distance
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if not _has_line_of_sight(origin, enemy.global_position):
			continue
		var distance := origin.distance_squared_to(enemy.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = enemy
	return nearest


func _nearest_enemy() -> GrayboxEnemy:
	var nearest: GrayboxEnemy
	var attack_range := _get_current_weapon_attack_range()
	var nearest_distance := attack_range * attack_range
	var attack_origin := _get_safe_player_attack_origin()
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if not _has_line_of_sight(attack_origin, enemy.global_position):
			continue
		var distance := player.global_position.distance_squared_to(enemy.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = enemy
	return nearest


func _has_line_of_sight(origin: Vector2, target_position: Vector2) -> bool:
	var offset := target_position - origin
	if offset.length() <= 0.01 or not is_instance_valid(room_visual):
		return true
	var hit: Dictionary = room_visual.raycast_environment(origin, offset.normalized(), offset.length(), 2.0)
	return not bool(hit.get("hit", false))


func _update_enemy_combat_targets() -> void:
	if enemies.is_empty():
		return
	var companion_available := is_instance_valid(skill_companion)
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		if not companion_available:
			enemy.target = player
			continue
		var player_distance := enemy.global_position.distance_to(player.global_position)
		var companion_distance := enemy.global_position.distance_to(skill_companion.global_position)
		enemy.target = skill_companion if companion_distance <= 260.0 and companion_distance < player_distance * 0.92 else player


func _on_skill_companion_died() -> void:
	if not is_instance_valid(skill_companion):
		return
	skill_companion = null
	_companion_cooldown = COMPANION_COOLDOWN
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.target = player
	_show_message("仆从倒下了，召唤进入15秒冷却。", 1.8)


func _clear_skill_companion() -> void:
	if is_instance_valid(skill_companion):
		skill_companion.queue_free()
	skill_companion = null
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.target = player


func _safe_position_near_player(distance: float) -> Vector2:
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var candidate: Vector2 = player.global_position + Vector2(direction) * distance
		if room_visual.is_point_clear(candidate, 28.0):
			return candidate
	return player.global_position


func _find_safe_teleport_position() -> Vector2:
	var best_position := player.global_position
	var best_score := -INF
	var candidates: Array[Vector2] = [room_rect.get_center()]
	for _index in range(96):
		candidates.append(Vector2(
			_room_rng.randf_range(room_rect.position.x + 76.0, room_rect.end.x - 76.0),
			_room_rng.randf_range(room_rect.position.y + 76.0, room_rect.end.y - 76.0)
		))
	for candidate in candidates:
		var score := _teleport_safety_score(candidate)
		if score > best_score:
			best_score = score
			best_position = candidate
	return best_position


func _teleport_safety_score(candidate: Vector2) -> float:
	if not room_visual.is_point_clear(candidate, 34.0):
		return -INF
	var score := 0.0
	var nearest_melee := INF
	var nearest_enemy_distance := INF
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance := candidate.distance_to(enemy.global_position)
		nearest_enemy_distance = minf(nearest_enemy_distance, distance)
		if enemy is MagmaEnemy or (not enemy is DarkMageEnemy and not enemy is SkeletonArcherEnemy):
			nearest_melee = minf(nearest_melee, distance)
		if enemy is SkeletonArcherEnemy and enemy.attack_state == SkeletonArcherEnemy.AttackState.TELEGRAPH:
			var arrow_line_point := Geometry2D.get_closest_point_to_segment(candidate, enemy.global_position, enemy.locked_trajectory_end)
			if candidate.distance_to(arrow_line_point) < 72.0:
				return -1000000.0
		if enemy is MagmaEnemy and enemy.attack_state == MagmaEnemy.AttackState.TELEGRAPH:
			if candidate.distance_to(enemy.global_position) < MagmaEnemy.SLAM_RADIUS + 38.0:
				return -1000000.0
	if nearest_melee < 190.0:
		return -1000000.0 + nearest_melee
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		var projectile := node as EnemyProjectile
		if not is_instance_valid(projectile):
			continue
		var remaining_distance := maxf(0.0, projectile.max_distance - float(projectile.get("_travelled")))
		var trajectory_end := projectile.global_position + projectile.direction * minf(900.0, remaining_distance)
		var closest := Geometry2D.get_closest_point_to_segment(candidate, projectile.global_position, trajectory_end)
		var projectile_clearance := candidate.distance_to(closest)
		if projectile_clearance < 76.0:
			return -1000000.0 + projectile_clearance
		score += minf(220.0, projectile_clearance) * 0.08
	if is_finite(nearest_melee):
		score += minf(520.0, nearest_melee) * 1.4
	if is_finite(nearest_enemy_distance):
		score += minf(420.0, nearest_enemy_distance) * 0.45
	var wall_clearance := minf(
		minf(candidate.x - room_rect.position.x, room_rect.end.x - candidate.x),
		minf(candidate.y - room_rect.position.y, room_rect.end.y - candidate.y)
	)
	return score + minf(180.0, wall_clearance) * 0.25


func _update_coins(delta: float) -> void:
	# 钱币节点自行处理1秒等待和吸附；主场景只负责批量写入已收集货币。
	for index in range(_coins.size() - 1, -1, -1):
		if not is_instance_valid(_coins[index]):
			_coins.remove_at(index)
	GameState.add_currencies(_pending_collected_currencies)
	_pending_collected_currencies = {"silver": 0, "gold": 0, "diamond": 0}


func _update_weapon_pickups() -> void:
	for index in range(_weapon_pickups.size() - 1, -1, -1):
		var pickup := _weapon_pickups[index]
		if not is_instance_valid(pickup):
			_weapon_pickups.remove_at(index)
			continue
		pickup.can_swap = room_mode == RoomMode.COMBAT and room_cleared


func _update_offscreen_indicators() -> void:
	if not is_instance_valid(_offscreen_indicator_layer):
		return
	var targets: Array[Dictionary] = []
	if room_mode == RoomMode.COMBAT:
		for enemy in enemies:
			if is_instance_valid(enemy) and not bool(enemy.get("_dying")):
				targets.append({"kind": &"enemy", "position": enemy.global_position})
		if is_instance_valid(chest) and not chest.locked and not chest.opened:
			targets.append({"kind": &"chest", "position": chest.global_position})
	_offscreen_indicator_layer.set_world_targets(targets)


func _maybe_spawn_weapon_drop(source: StringName, chance: float, origin: Vector2) -> void:
	if randf() <= chance:
		_spawn_weapon_drop(source, origin)


func _spawn_weapon_drop(source: StringName, origin: Vector2, forced_weapon: Dictionary = {}) -> WeaponPickup:
	var weapon := forced_weapon.duplicate(true) if not forced_weapon.is_empty() else WeaponCatalog.roll_weapon(source)
	var pickup := WEAPON_PICKUP_SCENE.instantiate() as WeaponPickup
	pickup.name = "%s_%s_Drop" % [String(weapon.get("id", "staff")), String(weapon.get("rarity", "C"))]
	add_child(pickup)
	pickup.global_position = Vector2(
		clampf(origin.x + randf_range(-28.0, 28.0), room_rect.position.x + 70.0, room_rect.end.x - 70.0),
		clampf(origin.y + randf_range(-28.0, 28.0), room_rect.position.y + 80.0, room_rect.end.y - 70.0)
	)
	pickup.configure(weapon, player)
	pickup.can_swap = room_mode == RoomMode.COMBAT and room_cleared
	_weapon_pickups.append(pickup)
	return pickup


func _nearest_weapon_pickup() -> WeaponPickup:
	var nearest: WeaponPickup
	var nearest_distance := INF
	for pickup in _weapon_pickups:
		if not is_instance_valid(pickup):
			continue
		var distance := player.global_position.distance_squared_to(pickup.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = pickup
	return nearest


func _swap_with_pickup(pickup: WeaponPickup) -> void:
	if not room_cleared or not is_instance_valid(pickup) or not pickup.is_near_player():
		_show_message("必须清理全部怪物并靠近法杖后才能切换。", 1.4)
		return
	var old_weapon := current_weapon.duplicate(true)
	var new_weapon := pickup.weapon.duplicate(true)
	_equip_weapon(new_weapon, false)
	pickup.set_weapon(old_weapon)
	_show_message("已装备%s；原法杖留在地面，可再次换回。" % WeaponCatalog.display_label(current_weapon), 2.2)


func _equip_weapon(weapon: Dictionary, show_message: bool = true) -> void:
	current_weapon = weapon.duplicate(true) if WeaponCatalog.is_valid_weapon(weapon) else WeaponCatalog.initial_weapon()
	_attack_timer = 0.25
	if is_instance_valid(player):
		player.set_weapon_texture_path(String(current_weapon.get("texture_path", "")))
	_sync_familiars()
	_update_hud()
	if show_message:
		_show_message("已装备%s。" % WeaponCatalog.display_label(current_weapon), 1.6)


func _sync_familiars() -> void:
	for familiar in _familiars:
		if is_instance_valid(familiar):
			familiar.queue_free()
	_familiars.clear()
	_familiar_orbit_elapsed = 0.0
	_familiar_refresh_timer = FAMILIAR_REFRESH_INTERVAL
	if StringName(current_weapon.get("style", &"")) != &"summon" or not is_instance_valid(player):
		return
	_refill_familiars()


func _refill_familiars() -> void:
	if StringName(current_weapon.get("style", &"")) != &"summon" or not is_instance_valid(player):
		return
	var color := WeaponCatalog.rarity_color(StringName(current_weapon.get("rarity", &"C")))
	var desired_count := int(current_weapon.get("familiar_count", 1))
	while _familiars.size() < desired_count:
		var familiar := FAMILIAR_SCENE.instantiate() as WeaponFamiliar
		add_child(familiar)
		familiar.configure(color)
		_familiars.append(familiar)


func _refresh_familiars_for_new_room() -> void:
	if StringName(current_weapon.get("style", &"")) != &"summon":
		return
	_sync_familiars()
	_familiar_refresh_timer = FAMILIAR_REFRESH_INTERVAL


func _try_absorb_damage_with_familiar(_amount: float) -> bool:
	if room_mode != RoomMode.COMBAT or StringName(current_weapon.get("style", &"")) != &"summon":
		return false
	for index in range(_familiars.size() - 1, -1, -1):
		if not is_instance_valid(_familiars[index]) or not _familiars[index].is_available():
			_familiars.remove_at(index)
	if _familiars.is_empty():
		return false
	var familiar: WeaponFamiliar = _familiars.pop_back()
	if is_instance_valid(familiar):
		familiar.consume()
	_show_message("星灵挡下了攻击 · 剩余%d/%d" % [_familiars.size(), int(current_weapon.get("familiar_count", 1))], 1.2)
	return true


func _on_action_received(action_type: InputRouter.ActionType, _source: String, _captured_at_msec: int, _confidence: float) -> void:
	if get_tree().paused:
		if is_instance_valid(_introduction_menu) and _introduction_menu.visible:
			_introduction_menu.handle_action(action_type)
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
	if is_instance_valid(_skill_terminal_menu) and _skill_terminal_menu.visible:
		match action_type:
			InputRouter.ActionType.LOOK_LEFT:
				_skill_terminal_menu.navigate(-1)
			InputRouter.ActionType.LOOK_RIGHT:
				_skill_terminal_menu.navigate(1)
			InputRouter.ActionType.CLENCH:
				_skill_terminal_menu.confirm_selection()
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
		&"skill_3":
			_cast_skill_three()
		&"skill_bloodlust":
			_cast_bloodlust()
		&"skill_companion":
			_cast_companion()
		&"skill_teleport":
			_cast_teleport()
		&"skill_harden":
			_cast_harden()


func _cast_skill_one() -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		_show_message("闪电需要攻击范围内存在敌人。", 1.2)
		return
	if _skill_one_cooldown > 0.0:
		_show_message("闪电还在冷却。", 1.0)
		return
	var attack_range := _get_attack_range()
	var targets: Array[GrayboxEnemy] = []
	for enemy in enemies:
		if is_instance_valid(enemy) and player.global_position.distance_to(enemy.global_position) <= attack_range:
			targets.append(enemy)
	if targets.is_empty():
		_show_message("攻击范围内没有敌人，闪电未释放。", 1.2)
		return
	_skill_one_cooldown = SKILL_ONE_COOLDOWN
	player.play_cast_animation()
	_spawn_thunder_burst(6, attack_range)
	# 闪电是独立技能伤害，不继承成长法阵的法杖伤害百分比。
	var damage := GameState.get_skill_one_damage()
	for enemy in targets:
		if is_instance_valid(enemy):
			enemy.take_damage(damage)
	_show_message("闪电已释放：%d个敌人受到%.0f点伤害，进入12秒冷却。" % [targets.size(), damage], 2.0)


func _spawn_thunder_burst(strike_count: int, effect_radius: float = -1.0) -> void:
	var radius := _get_attack_range() if effect_radius <= 0.0 else effect_radius
	for index in range(strike_count):
		var effect := THUNDER_EFFECT_SCENE.instantiate()
		effect.add_to_group("combat_effects")
		add_child(effect)
		var direction := Vector2.from_angle(randf_range(0.0, TAU))
		var offset := direction * sqrt(randf()) * radius
		effect.global_position = Vector2(
			clampf(player.global_position.x + offset.x, room_rect.position.x + 70.0, room_rect.end.x - 70.0),
			clampf(player.global_position.y + offset.y, room_rect.position.y + 100.0, room_rect.end.y - 80.0)
		)
		effect.start(float(index) * 0.045 + randf_range(0.0, 0.04))


func _cast_skill_three() -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		_show_message("狂暴只能在战斗中发动。", 1.2)
		return
	if _skill_three_active > 0.0 or _skill_three_cooldown > 0.0:
		_show_message("狂暴尚未就绪。", 1.0)
		return
	_skill_three_active = GameState.get_skill_three_duration()
	player.play_cast_animation()
	player.attack_speed_multiplier = 2.0
	_sync_player_buff_visuals()
	_show_message("狂暴已释放：普通攻击速度翻倍%.1f秒。" % _skill_three_active, 1.8)


func _cast_bloodlust() -> void:
	if room_mode != RoomMode.COMBAT or enemies.is_empty():
		_show_message("嗜血只能在战斗中发动。", 1.2)
		return
	if _bloodlust_active > 0.0 or _bloodlust_cooldown > 0.0:
		_show_message("嗜血尚未就绪。", 1.0)
		return
	_bloodlust_active = BLOODLUST_DURATION
	player.play_cast_animation()
	_sync_player_buff_visuals()
	_show_message("嗜血已释放：5秒内每次击杀恢复%.1f%%最大生命。" % (GameState.get_bloodlust_heal_fraction() * 100.0), 2.0)


func _cast_companion() -> void:
	if room_mode != RoomMode.COMBAT:
		_show_message("仆从只能在战斗房间召唤。", 1.2)
		return
	if is_instance_valid(skill_companion):
		_show_message("仆从仍在战斗。", 1.0)
		return
	if _companion_cooldown > 0.0:
		_show_message("仆从召唤还在冷却。", 1.0)
		return
	skill_companion = SKILL_COMPANION_SCENE.instantiate() as SkillCompanion
	add_child(skill_companion)
	skill_companion.configure(player, room_rect, room_visual as GrayboxRoomVisual, GameState.get_companion_max_health(), GameState.get_companion_damage())
	skill_companion.global_position = _safe_position_near_player(72.0)
	skill_companion.died.connect(_on_skill_companion_died)
	player.play_cast_animation()
	_show_message("仆从已释放：生命%.0f，伤害%.0f。" % [skill_companion.max_health, skill_companion.damage], 1.8)


func _cast_teleport() -> void:
	if room_mode != RoomMode.COMBAT:
		_show_message("瞬移只能在战斗房间发动。", 1.2)
		return
	if _teleport_cooldown > 0.0:
		_show_message("瞬移尚未就绪。", 1.0)
		return
	var destination := _find_safe_teleport_position()
	player.global_position = destination
	player.velocity = Vector2.ZERO
	_teleport_cooldown = GameState.get_teleport_cooldown()
	player.play_cast_animation()
	_show_message("瞬移已释放：已避开当前弹道，技能进入%.1f秒冷却。" % _teleport_cooldown, 1.9)


func _cast_harden() -> void:
	if room_mode != RoomMode.COMBAT:
		_show_message("硬化只能在战斗房间发动。", 1.2)
		return
	if _harden_active > 0.0 or _harden_cooldown > 0.0:
		_show_message("硬化尚未就绪。", 1.0)
		return
	_harden_active = HARDEN_DURATION
	player.set_temporary_health(GameState.get_harden_shield_health())
	player.play_cast_animation()
	_show_message("硬化已释放：获得%.0f点临时生命，持续8秒。" % player.temporary_health, 1.9)


func _interact() -> void:
	if _portal_transitioning:
		return
	if room_mode == RoomMode.HUB:
		if player.global_position.distance_to(_workbench_position()) <= INTERACTION_DISTANCE:
			_workbench_menu.open_menu()
			player.movement_input = Vector2.ZERO
		elif player.global_position.distance_to(_skill_terminal_position()) <= INTERACTION_DISTANCE:
			_skill_terminal_menu.open_menu()
			player.movement_input = Vector2.ZERO
		elif player.global_position.distance_to(_guide_sign_position()) <= INTERACTION_DISTANCE:
			_show_game_guide()
		elif player.global_position.distance_to(_monument_position()) <= INTERACTION_DISTANCE:
			_show_message(_deepest_room_text(), 2.0)
		elif is_instance_valid(portal) and portal.is_near_player(player):
			_activate_portal_and_enter(1)
		else:
			_show_message("附近没有可以交互的物体。", 1.2)
	elif room_cleared:
		var nearby_weapon := _nearest_weapon_pickup()
		var nearby_exit_portal := _nearby_exit_portal()
		if is_instance_valid(health_potion) and health_potion.is_near_player():
			var restored := health_potion.drink()
			if restored > 0.0:
				health_potion = null
				_show_message("喝下血瓶，恢复%.1f点生命。" % restored, 1.8)
			else:
				_show_message("生命已经是满的，血瓶暂时留在地上。", 1.5)
		elif is_instance_valid(chest) and not chest.opened and player.global_position.distance_to(chest.global_position) <= INTERACTION_DISTANCE:
			_open_chest()
		elif is_instance_valid(nearby_weapon) and nearby_weapon.is_near_player():
			_swap_with_pickup(nearby_weapon)
		elif is_instance_valid(nearby_exit_portal):
			_collect_remaining_coins()
			if nearby_exit_portal == elite_portal:
				_activate_portal_and_enter(room_number + 1, nearby_exit_portal, true)
			else:
				_activate_portal_and_enter(_normal_portal_destination_room(), nearby_exit_portal)
		else:
			_show_message("靠近血瓶、宝箱、法杖或传送门进行交互。", 1.2)
	else:
		_show_message("先完成当前房间的全部波次。", 1.2)


func _update_interaction_prompt() -> void:
	if _portal_transitioning:
		_prompt_label.text = "传送门正在启动……"
		return
	var nearby_weapon := _nearest_weapon_pickup()
	var nearby_exit_portal := _nearby_exit_portal()
	if room_mode == RoomMode.HUB:
		if player.global_position.distance_to(_workbench_position()) <= INTERACTION_DISTANCE:
			_prompt_label.text = "【咬牙】进入成长法阵"
		elif player.global_position.distance_to(_skill_terminal_position()) <= INTERACTION_DISTANCE:
			_prompt_label.text = "【咬牙】进入星术法阵"
		elif player.global_position.distance_to(_guide_sign_position()) <= INTERACTION_DISTANCE:
			_prompt_label.text = "【咬牙】阅读悬浮的《冒险指南》"
		elif player.global_position.distance_to(_monument_position()) <= INTERACTION_DISTANCE:
			_prompt_label.text = _deepest_room_text()
		elif is_instance_valid(portal) and portal.is_near_player(player):
			_prompt_label.text = "【咬牙】进入第1战斗房"
		else:
			_prompt_label.text = "靠近法阵、纪念碑、冒险指南或传送门，可以查看对应提示。"
	elif room_cleared:
		if is_instance_valid(health_potion) and health_potion.is_near_player():
			_prompt_label.text = "【咬牙】饮用血瓶，恢复5点生命"
		elif is_instance_valid(chest) and not chest.opened:
			if player.global_position.distance_to(chest.global_position) <= INTERACTION_DISTANCE:
				_prompt_label.text = "【咬牙】开启宝箱"
			elif is_instance_valid(nearby_weapon) and nearby_weapon.is_near_player():
				_prompt_label.text = _weapon_pickup_prompt(nearby_weapon)
			else:
				_prompt_label.text = "宝箱已解锁；可以开箱、换法杖或进入传送门"
		elif is_instance_valid(nearby_weapon) and nearby_weapon.is_near_player():
			_prompt_label.text = _weapon_pickup_prompt(nearby_weapon)
		elif is_instance_valid(nearby_exit_portal):
			_prompt_label.text = "【咬牙】进入神秘的房间" if nearby_exit_portal == elite_portal else "【咬牙】%s" % nearby_exit_portal.destination_label
		else:
			_prompt_label.text = "全部波次完成；传送门已经开启"
	else:
		if is_instance_valid(nearby_weapon) and nearby_weapon.is_near_player():
			_prompt_label.text = "%s已掉落；清理全部怪物后才能切换" % WeaponCatalog.display_label(nearby_weapon.weapon)
		elif _wave_transitioning:
			_prompt_label.text = "第%d波准备：避开地面的红色标记" % _pending_wave_number
		else:
			_prompt_label.text = "第%d/%d波 · 使用轮盘移动 · 【左看】【右看】释放技能" % [_current_wave, _total_waves]


func _weapon_pickup_prompt(pickup: WeaponPickup) -> String:
	return "【咬牙】切换为%s\n%s" % [
		WeaponCatalog.display_label(pickup.weapon),
		String(pickup.weapon.get("description", "拥有独特攻击方式的法杖。")),
	]


func _deepest_room_text() -> String:
	var highest := GameState.get_highest_room()
	return "远征纪念碑：当前存档最深抵达第%d房。" % highest if highest > 0 else "远征纪念碑：尚未进入过战斗房间。"


func _enter_hub(message: String = "已返回初始房间。") -> void:
	_portal_transitioning = false
	_clear_enemies()
	_clear_damage_numbers()
	_clear_chest()
	_clear_currency_pickups()
	_clear_weapon_pickups()
	_clear_portal()
	_clear_health_potion()
	_clear_spawn_markers()
	room_mode = RoomMode.HUB
	room_number = 0
	room_cleared = true
	_elite_challenge_active = false
	_elite_challenge_return_room = 1
	_room_has_chest = false
	_room_has_elite = false
	_total_waves = 0
	_current_wave = 0
	_pending_wave_number = 0
	_wave_transitioning = false
	_configure_hub_layout()
	_reset_combat_state()
	_equip_weapon(WeaponCatalog.initial_weapon(), false)
	player.room_bounds = room_rect
	player.global_position = room_visual.hub_player_spawn_position()
	player.restore_full_health()
	joystick.reset_position()
	_spawn_portal(room_visual.hub_portal_position(), "进入战斗")
	_show_message(message, 3.0)
	_refresh_room_visual()
	_update_camera_limits(true)
	queue_redraw()


func _enter_combat_room(number: int, elite_challenge: bool = false, return_room_number: int = -1) -> void:
	_portal_transitioning = false
	_clear_enemies()
	_clear_damage_numbers()
	_clear_chest()
	_clear_currency_pickups()
	_clear_weapon_pickups()
	_clear_portal()
	_clear_health_potion()
	_clear_spawn_markers()
	room_mode = RoomMode.COMBAT
	room_number = number
	GameState.record_room_reached(room_number)
	room_cleared = false
	_elite_challenge_active = elite_challenge
	_elite_challenge_return_room = return_room_number if return_room_number > 0 else number + 1
	_room_rng.seed = _run_seed + number * 104729 + (7919 if elite_challenge else 0)
	_configure_combat_layout()
	_total_waves = _room_rng.randi_range(2, 4)
	_current_wave = 1
	_pending_wave_number = 0
	_wave_spawn_timer = 0.0
	_wave_transitioning = false
	_room_has_chest = false if elite_challenge else (_force_next_chest or _room_rng.randf() < float(DEFAULT_ROOM_RULES.chest_chance))
	_room_has_elite = false if elite_challenge else (_force_next_elite or _room_rng.randf() < _elite_chance_for_room(number))
	if not elite_challenge:
		_force_next_chest = false
		_force_next_elite = false
	_update_force_button_text()
	player.room_bounds = room_rect
	player.global_position = _combat_player_spawn()
	joystick.reset_position()
	_refresh_skills_for_new_room()
	_refresh_familiars_for_new_room()
	_clear_skill_companion()
	if _room_has_chest:
		_spawn_chest()
	_spawn_wave_immediately(1)
	var event_text := " 精英试炼：本房间所有敌人均为精英。" if elite_challenge else ""
	if _room_has_chest:
		event_text += " 发现宝箱。"
	if _room_has_elite:
		event_text += " 精英怪将在最后一波出现。"
	_show_message("%s第%d房：共%d波敌人，房间边长%.0f。%s" % ["精英试炼 · " if elite_challenge else "", room_number, _total_waves, room_rect.size.x, event_text], 3.0)
	_refresh_room_visual()
	_update_camera_limits(false)
	queue_redraw()


func _spawn_enemy(index: int, count: int, is_elite: bool = false, spawn_position: Vector2 = Vector2.INF, type_index: int = -1) -> void:
	var selected_type_index := index if type_index < 0 else type_index
	# 精英怪沿用当前房间的怪物组合，而不是永远强制生成血怪。
	var enemy_scene := _normal_enemy_scene_for_room(room_number, selected_type_index)
	var enemy := enemy_scene.instantiate() as GrayboxEnemy
	if enemy is DarkMageEnemy:
		enemy.name = "%sDarkMage_W%d_%d" % ["Elite" if is_elite else "", _current_wave, index]
	elif enemy is SkeletonArcherEnemy:
		enemy.name = "%sSkeletonArcher_W%d_%d" % ["Elite" if is_elite else "", _current_wave, index]
	elif enemy is MagmaEnemy:
		enemy.name = "%sMagmaMonster_W%d_%d" % ["Elite" if is_elite else "", _current_wave, index]
	elif enemy is PoisonerEnemy:
		enemy.name = "%sPoisoner_W%d_%d" % ["Elite" if is_elite else "", _current_wave, index]
	elif enemy is DarkTurretEnemy:
		enemy.name = "%sDarkTurret_W%d_%d" % ["Elite" if is_elite else "", _current_wave, index]
	else:
		enemy.name = "%sBloodMonster_W%d_%d" % ["Elite" if is_elite else "", _current_wave, index]
	add_child(enemy)
	enemy.configure(player, room_rect, room_number, is_elite, DEFAULT_ENEMY_ARCHETYPE)
	enemy.set_room_environment(room_visual as GrayboxRoomVisual)
	if spawn_position.is_finite():
		enemy.global_position = spawn_position
	else:
		var rows := int(DEFAULT_ROOM_RULES.enemy_rows)
		var column := int(index / rows)
		var row := index % rows
		var spacing_x := float(DEFAULT_ROOM_RULES.enemy_spacing_x)
		var start_x := room_rect.end.x - 230.0 - float(maxi(0, int((count - 1) / rows))) * spacing_x
		enemy.global_position = Vector2(start_x + float(column) * spacing_x, room_rect.get_center().y - 75.0 + float(row) * 150.0)
	enemy.defeated.connect(_on_enemy_defeated)
	enemy.damaged.connect(_on_enemy_damaged)
	enemies.append(enemy)


func _normal_enemy_scene_for_room(number: int, index: int) -> PackedScene:
	var available: Array[PackedScene] = [ENEMY_SCENE, SKELETON_ARCHER_ENEMY_SCENE]
	if number >= 2:
		available.append(MAGMA_ENEMY_SCENE)
		available.append(POISONER_ENEMY_SCENE)
	if number >= 3:
		available.append(DARK_MAGE_ENEMY_SCENE)
		available.append(DARK_TURRET_ENEMY_SCENE)
	return available[index % available.size()]


func _configure_hub_layout() -> void:
	room_rect = Rect2(ROOM_WORLD_CENTER - Vector2.ONE * HUB_ROOM_SIZE * 0.5, Vector2.ONE * HUB_ROOM_SIZE)
	room_obstacles.clear()
	_refresh_room_visual()


func _configure_combat_layout() -> void:
	var side := float(COMBAT_ROOM_SIZES[_room_rng.randi_range(0, COMBAT_ROOM_SIZES.size() - 1)])
	room_rect = Rect2(ROOM_WORLD_CENTER - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	room_obstacles.clear()
	var desired_count := _room_rng.randi_range(2, 6)
	var player_spawn := _combat_player_spawn()
	for _attempt in range(100):
		if room_obstacles.size() >= desired_count:
			break
		var horizontal := _room_rng.randf() < 0.55
		var obstacle_size := Vector2(
			_room_rng.randf_range(100.0, 190.0) if horizontal else _room_rng.randf_range(68.0, 112.0),
			_room_rng.randf_range(62.0, 105.0) if horizontal else _room_rng.randf_range(118.0, 190.0)
		)
		var center := Vector2(
			_room_rng.randf_range(room_rect.position.x + 160.0, room_rect.end.x - 160.0),
			_room_rng.randf_range(room_rect.position.y + 160.0, room_rect.end.y - 160.0)
		)
		var candidate := Rect2(center - obstacle_size * 0.5, obstacle_size)
		if candidate.grow(125.0).has_point(player_spawn) or candidate.grow(155.0).has_point(room_rect.get_center()):
			continue
		var overlaps_existing := false
		for existing in room_obstacles:
			if existing.grow(76.0).intersects(candidate):
				overlaps_existing = true
				break
		if not overlaps_existing:
			room_obstacles.append(candidate)
	_refresh_room_visual()


func _combat_player_spawn() -> Vector2:
	return room_rect.get_center() + Vector2(-room_rect.size.x * 0.34, 0.0)


func _wave_normal_enemy_count(wave_number: int) -> int:
	var base_count := int(DEFAULT_ROOM_RULES.normal_enemy_count(room_number))
	if wave_number <= 1:
		return base_count
	return clampi(base_count - 1 + _room_rng.randi_range(0, 2), 2, 7)


func _elite_chance_for_room(number: int) -> float:
	var base_chance := float(DEFAULT_ROOM_RULES.elite_chance)
	return minf(MAX_ELITE_CHANCE, base_chance + ELITE_CHANCE_PER_ROOM * float(maxi(0, number - 1)))


func _build_wave_spawns(wave_number: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var normal_count := _wave_normal_enemy_count(wave_number)
	var reserved_positions: Array[Vector2] = [player.global_position, room_rect.get_center()]
	if is_instance_valid(chest):
		reserved_positions.append(chest.global_position)
	for index in range(normal_count):
		var position := _random_clear_position(56.0, 250.0 if wave_number > 1 else 340.0, reserved_positions)
		reserved_positions.append(position)
		result.append({
			"position": position,
			"elite": _elite_challenge_active,
			"type_index": (wave_number - 1) * 7 + index,
		})
	if not _elite_challenge_active and wave_number == _total_waves and _room_has_elite:
		var elite_position := _random_clear_position(72.0, 300.0, reserved_positions)
		var elite_type_count := clampi(room_number * 2, 2, 6)
		var elite_type_index := _room_rng.randi_range(0, elite_type_count - 1)
		result.append({"position": elite_position, "elite": true, "type_index": elite_type_index})
	return result


func _spawn_wave_immediately(wave_number: int) -> void:
	_current_wave = wave_number
	var spawn_data := _build_wave_spawns(wave_number)
	for index in range(spawn_data.size()):
		var entry: Dictionary = spawn_data[index]
		_spawn_enemy(index, spawn_data.size(), bool(entry.elite), Vector2(entry.position), int(entry.type_index))


func _begin_next_wave() -> void:
	_wave_transitioning = true
	_pending_wave_number = _current_wave + 1
	_wave_spawn_timer = WAVE_TELEGRAPH_DURATION
	_pending_wave_spawns = _build_wave_spawns(_pending_wave_number)
	_clear_spawn_markers()
	for entry in _pending_wave_spawns:
		var marker := ENEMY_SPAWN_MARKER_SCENE.instantiate() as EnemySpawnMarker
		add_child(marker)
		marker.global_position = Vector2(entry.position)
		marker.configure(WAVE_TELEGRAPH_DURATION)
		_spawn_markers.append(marker)
	_show_message("第%d/%d波准备，避开红色标记！" % [_pending_wave_number, _total_waves], 0.8)


func _update_wave_sequence(delta: float) -> void:
	if not _wave_transitioning or room_mode != RoomMode.COMBAT:
		return
	_wave_spawn_timer = maxf(0.0, _wave_spawn_timer - delta)
	for marker in _spawn_markers:
		if is_instance_valid(marker):
			marker.set_remaining(_wave_spawn_timer)
	if _wave_spawn_timer > 0.0:
		return
	_current_wave = _pending_wave_number
	var spawn_data := _pending_wave_spawns.duplicate(true)
	_clear_spawn_markers()
	_pending_wave_spawns.clear()
	_wave_transitioning = false
	for index in range(spawn_data.size()):
		var entry: Dictionary = spawn_data[index]
		_spawn_enemy(index, spawn_data.size(), bool(entry.elite), Vector2(entry.position), int(entry.type_index))
	_show_message("第%d/%d波开始！" % [_current_wave, _total_waves], 1.5)


func _random_clear_position(clearance: float, min_distance: float, forbidden_positions: Array) -> Vector2:
	for _attempt in range(80):
		var candidate := Vector2(
			_room_rng.randf_range(room_rect.position.x + 90.0, room_rect.end.x - 90.0),
			_room_rng.randf_range(room_rect.position.y + 90.0, room_rect.end.y - 90.0)
		)
		if not room_visual.is_point_clear(candidate, clearance):
			continue
		var too_close := false
		for forbidden in forbidden_positions:
			if candidate.distance_to(Vector2(forbidden)) < min_distance:
				too_close = true
				break
		if not too_close:
			return candidate
	# 极端布局下使用规则网格兜底，保证不会把实体放进障碍物。
	for y in range(int(room_rect.position.y + 100.0), int(room_rect.end.y - 100.0), 100):
		for x in range(int(room_rect.position.x + 100.0), int(room_rect.end.x - 100.0), 100):
			var fallback := Vector2(x, y)
			if room_visual.is_point_clear(fallback, clearance):
				return fallback
	return room_rect.get_center()


func _spawn_chest() -> void:
	chest = CHEST_SCENE.instantiate()
	chest.name = "RoomChest"
	add_child(chest)
	chest.global_position = _random_clear_position(74.0, 220.0, [player.global_position, room_rect.get_center()])


func _on_enemy_defeated(enemy: GrayboxEnemy, drop_position: Vector2) -> void:
	var was_elite := enemy.is_elite
	enemies.erase(enemy)
	if _bloodlust_active > 0.0:
		var restored := player.heal(player.max_health * GameState.get_bloodlust_heal_fraction())
		if restored > 0.0:
			_show_message("嗜血：击杀恢复%.1f点生命。" % restored, 1.0)
	if was_elite:
		_spawn_loot(&"silver", randi_range(ELITE_SILVER_DROP_RANGE.x, ELITE_SILVER_DROP_RANGE.y), drop_position)
		_spawn_loot(&"gold", randi_range(ELITE_GOLD_DROP_RANGE.x, ELITE_GOLD_DROP_RANGE.y), drop_position)
		_spawn_loot(&"diamond", randi_range(ELITE_DIAMOND_DROP_RANGE.x, ELITE_DIAMOND_DROP_RANGE.y), drop_position)
		_maybe_spawn_weapon_drop(&"elite", ELITE_WEAPON_DROP_CHANCE, drop_position)
	else:
		_spawn_loot(&"silver", 1, drop_position)
		_maybe_spawn_weapon_drop(&"normal", NORMAL_WEAPON_DROP_CHANCE, drop_position)
	if enemies.is_empty():
		_on_wave_finished()


func _on_wave_finished() -> void:
	if room_mode != RoomMode.COMBAT or room_cleared or _wave_transitioning or not enemies.is_empty():
		return
	if _current_wave < _total_waves:
		_begin_next_wave()
	else:
		_complete_combat_room()


func _complete_combat_room() -> void:
	room_cleared = true
	_wave_transitioning = false
	if is_instance_valid(chest):
		chest.unlock()
	if _elite_challenge_active:
		_spawn_portal(room_rect.get_center(), "返回正常关卡")
		_show_message("精英试炼完成！灰黑传送门已经关闭，请从中央传送门返回正常关卡。", 3.0)
	else:
		var has_elite_route := _force_next_elite_portal or _room_rng.randf() < ELITE_PORTAL_CHANCE
		_force_next_elite_portal = false
		_update_force_button_text()
		if has_elite_route:
			_spawn_portal(room_rect.get_center() + Vector2(-112.0, 0.0), "进入下一关")
			_spawn_elite_portal(room_rect.get_center() + Vector2(112.0, 0.0), "神秘的房间")
			_show_message("全部%d波敌人已消灭！出现了一个灰黑色的神秘传送门。" % _total_waves, 3.0)
		else:
			_spawn_portal(room_rect.get_center(), "进入下一关")
			if is_instance_valid(chest):
				_show_message("全部%d波敌人已消灭！宝箱和中央传送门已经解锁。" % _total_waves, 3.0)
			else:
				_show_message("全部%d波敌人已消灭！中央传送门已经开启。" % _total_waves, 3.0)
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
	var drops_potion := _force_chest_potion or (not _force_chest_loot and _room_rng.randf() < CHEST_HEALTH_POTION_CHANCE)
	_force_chest_potion = false
	_force_chest_loot = false
	if drops_potion:
		_spawn_health_potion(chest.global_position + Vector2(0.0, 68.0))
		_show_message("宝箱中发现一瓶血瓶！靠近后咬牙可恢复5点生命。", 2.2)
		return
	_spawn_loot(&"silver", randi_range(4, 7), chest.global_position)
	_spawn_loot(&"gold", randi_range(1, 2), chest.global_position)
	_maybe_spawn_weapon_drop(&"chest", CHEST_WEAPON_DROP_CHANCE, chest.global_position + Vector2(0.0, 46.0))
	_show_message("宝箱开启！获得银币、金币，并有20%概率发现法杖。", 2.2)


func _spawn_health_potion(position: Vector2) -> void:
	_clear_health_potion()
	health_potion = HEALTH_POTION_SCENE.instantiate() as HealthPotion
	add_child(health_potion)
	health_potion.global_position = position
	health_potion.configure(player, 5.0)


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


func _on_player_temporary_health_changed(_current: float, _maximum: float) -> void:
	_update_hud()


func _on_player_temporary_health_depleted() -> void:
	if _harden_active <= 0.0:
		return
	_harden_active = 0.0
	_harden_cooldown = HARDEN_COOLDOWN
	_show_message("硬化的临时生命已经耗尽，开始冷却。", 1.5)


func _on_game_state_changed() -> void:
	_apply_persistent_stats(room_mode == RoomMode.HUB)
	_update_hud()


func _apply_accessibility_settings() -> void:
	if not is_instance_valid(joystick):
		return
	var scale := float(GameState.get_setting(&"joystick_scale", 1.0))
	var diameter := 180.0 * scale
	joystick.deadzone = float(GameState.get_setting(&"joystick_deadzone", 0.12))
	var handedness := String(GameState.get_setting(&"handedness", "left"))
	joystick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	joystick.configure_layout(handedness, diameter)
	var input_mode := String(GameState.get_setting(&"input_mode", "two_hands"))
	if input_mode == "headset":
		_layout_headset_action_buttons()
	elif handedness == "right":
		_layout_action_buttons(Control.PRESET_BOTTOM_LEFT, [14.0, 188.0, 362.0])
	else:
		_layout_action_buttons(Control.PRESET_BOTTOM_RIGHT, [-526.0, -352.0, -178.0])
	# 三个按钮同时是动作状态提示与无耳机时的触屏入口，因此始终显示。
	_left_button.visible = true
	_right_button.visible = true
	_clench_button.visible = true


func _layout_action_buttons(anchor_preset: Control.LayoutPreset, left_offsets: Array) -> void:
	var buttons: Array[CooldownActionButton] = [_left_button, _right_button, _clench_button]
	for index in range(buttons.size()):
		buttons[index].set_anchors_preset(anchor_preset)
		var left := float(left_offsets[index])
		_set_offsets(buttons[index], left, -140.0, left + 164.0, -22.0)


func _layout_headset_action_buttons() -> void:
	# 耳机模式下两个技能状态分别贴近屏幕左右侧，便于建立“左看/右看”映射；
	# 咬牙交互仍放在底部中央，鼠标或触摸测试也能直接使用。
	_left_button.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_set_offsets(_left_button, 14.0, -59.0, 178.0, 59.0)
	_right_button.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_set_offsets(_right_button, -178.0, -59.0, -14.0, 59.0)
	_clench_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_set_offsets(_clench_button, -82.0, -140.0, 82.0, -22.0)


func _on_bci_classification_received(action_name: String, _class_id: int, _confidence: float, _capture_start: int, _capture_end: int, _result_msec: int, _event_id: String, _source: String) -> void:
	# 当前 inputds 游戏总线只传最终动作，插件中的 confidence=1.0 是占位值，
	# 并非模型的真实置信度，因此这里不显示会产生误导的百分比。
	_bci_result_text = "识别到  %s" % _bci_action_display_name(action_name)
	_bci_result_color = _bci_action_color(action_name)
	_bci_result_until_msec = Time.get_ticks_msec() + 650


func _on_bci_classification_rejected(_action_name: String, _confidence: float, reason: String) -> void:
	_bci_result_text = "本次输入未触发：%s" % reason
	_bci_result_color = Color("#ffb3a7")
	_bci_result_until_msec = Time.get_ticks_msec() + 900


func _update_bci_status() -> void:
	if not is_instance_valid(_bci_status_label):
		return
	if Time.get_ticks_msec() < _bci_result_until_msec:
		_bci_status_label.text = _bci_result_text
		_bci_status_label.add_theme_color_override("font_color", _bci_result_color)
		return
	_bci_status_label.text = ""


func _bci_action_display_name(action_name: String) -> String:
	match action_name:
		"look_left": return "左看"
		"look_right": return "右看"
		"clench": return "咬牙"
	return "静息"


func _bci_action_color(action_name: String) -> Color:
	match action_name:
		"look_left": return Color("#63dfff")
		"look_right": return Color("#dd72ff")
		"clench": return Color("#ffc45c")
	return Color("#8deeff")


func _apply_persistent_stats(restore_health: bool) -> void:
	if not is_instance_valid(player):
		return
	player.apply_persistent_stats(GameState.get_max_health(), GameState.get_move_speed(), restore_health)


func _on_workbench_closed() -> void:
	_show_message("已离开成长法阵，所有购买均已保存。", 1.8)


func _on_workbench_action_message(text_value: String) -> void:
	_show_message(text_value, 1.5)


func _on_skill_terminal_closed() -> void:
	_show_message("已离开星术法阵，所有更改均已保存。", 1.8)


func _on_skill_terminal_action_message(text_value: String) -> void:
	_show_message(text_value, 1.5)


func _on_player_died() -> void:
	_show_message("魔法师倒下了……正在返回初始房间。", 2.0)
	await get_tree().create_timer(player.get_death_animation_duration(), false).timeout
	_enter_hub("你已在初始房间复活，生命已经回满。")


func _reset_combat_state() -> void:
	_refresh_skills_for_new_room()
	_clear_skill_companion()


func _refresh_skills_for_new_room() -> void:
	_attack_timer = 0.35
	_skill_one_cooldown = 0.0
	_skill_three_cooldown = 0.0
	_skill_three_active = 0.0
	_bloodlust_cooldown = 0.0
	_bloodlust_active = 0.0
	_companion_cooldown = 0.0
	_teleport_cooldown = 0.0
	_harden_cooldown = 0.0
	_harden_active = 0.0
	player.attack_speed_multiplier = 1.0
	player.set_invulnerable(false)
	player.clear_temporary_health()
	_sync_player_buff_visuals()


func _sync_player_buff_visuals() -> void:
	if is_instance_valid(player):
		player.set_buff_visuals(_skill_three_active > 0.0, _bloodlust_active > 0.0)


func _clear_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("room_enemies"):
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	for effect in get_tree().get_nodes_in_group("combat_effects"):
		if is_instance_valid(effect):
			effect.queue_free()
	_pending_wave_spawns.clear()
	_wave_transitioning = false


func _clear_enemy_projectiles() -> void:
	for projectile in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(projectile):
			projectile.queue_free()


func _clear_damage_numbers() -> void:
	for number in get_tree().get_nodes_in_group("damage_numbers"):
		if is_instance_valid(number):
			number.queue_free()


func _clear_chest() -> void:
	if is_instance_valid(chest):
		chest.queue_free()
	chest = null


func _clear_portal() -> void:
	if is_instance_valid(portal):
		portal.queue_free()
	portal = null
	if is_instance_valid(elite_portal):
		elite_portal.queue_free()
	elite_portal = null


func _spawn_portal(position: Vector2, label_text: String) -> void:
	if is_instance_valid(portal):
		portal.queue_free()
	portal = ROOM_PORTAL_SCENE.instantiate() as RoomPortal
	add_child(portal)
	portal.global_position = position
	portal.configure(label_text, false)


func _spawn_elite_portal(position: Vector2, label_text: String) -> void:
	if is_instance_valid(elite_portal):
		elite_portal.queue_free()
	elite_portal = ROOM_PORTAL_SCENE.instantiate() as RoomPortal
	add_child(elite_portal)
	elite_portal.global_position = position
	elite_portal.configure(label_text, true)


func _nearby_exit_portal() -> RoomPortal:
	var nearest: RoomPortal = null
	var nearest_distance := INF
	for candidate in [portal, elite_portal]:
		if not is_instance_valid(candidate) or not candidate.is_near_player(player):
			continue
		var distance := player.global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance
	return nearest


func _normal_portal_destination_room() -> int:
	return _elite_challenge_return_room if _elite_challenge_active else room_number + 1


func _activate_portal_and_enter(next_room_number: int, target_portal: RoomPortal = null, enter_elite_challenge: bool = false) -> void:
	var active_portal := target_portal if is_instance_valid(target_portal) else portal
	if _portal_transitioning or not is_instance_valid(active_portal):
		return
	_portal_transitioning = true
	player.movement_input = Vector2.ZERO
	var animation_duration := active_portal.begin_activation()
	if animation_duration > 0.0:
		await get_tree().create_timer(animation_duration, false).timeout
	if is_instance_valid(active_portal) and (portal == active_portal or elite_portal == active_portal):
		_enter_combat_room(next_room_number, enter_elite_challenge, next_room_number)
	else:
		_portal_transitioning = false


func _clear_health_potion() -> void:
	if is_instance_valid(health_potion):
		health_potion.queue_free()
	health_potion = null


func _clear_spawn_markers() -> void:
	for marker in _spawn_markers:
		if is_instance_valid(marker):
			marker.queue_free()
	_spawn_markers.clear()
	for marker in get_tree().get_nodes_in_group("enemy_spawn_markers"):
		if is_instance_valid(marker):
			marker.queue_free()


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


func _clear_weapon_pickups() -> void:
	for pickup in _weapon_pickups:
		if is_instance_valid(pickup):
			pickup.queue_free()
	_weapon_pickups.clear()


func _workbench_position() -> Vector2:
	return room_visual.workbench_position() if is_instance_valid(room_visual) else Vector2(room_rect.get_center().x - 120.0, room_rect.get_center().y)


func _skill_terminal_position() -> Vector2:
	return room_visual.skill_terminal_position() if is_instance_valid(room_visual) else room_rect.get_center() + Vector2(135.0, -40.0)


func _monument_position() -> Vector2:
	return room_visual.monument_position() if is_instance_valid(room_visual) else room_rect.get_center() + Vector2(-250.0, -155.0)


func _guide_sign_position() -> Vector2:
	return room_visual.guide_sign_position() if is_instance_valid(room_visual) else room_rect.get_center() + Vector2(-250.0, 165.0)


func _right_door_position() -> Vector2:
	if is_instance_valid(portal):
		return portal.global_position
	return room_visual.right_door_position() if is_instance_valid(room_visual) else room_rect.get_center()


func _refresh_room_visual() -> void:
	if is_instance_valid(room_visual):
		room_visual.configure(room_rect, room_mode == RoomMode.HUB, true, room_obstacles)


func _update_camera_limits(reset_smoothing: bool = false) -> void:
	if not is_instance_valid(_camera):
		return
	# 玩家即使走到房间边缘也尽量保持在屏幕中央；越过边界的视野
	# 由RoomVisual绘制为纯黑，而不是用相机限制把玩家推向画面边缘。
	_camera.limit_left = -10000000
	_camera.limit_top = -10000000
	_camera.limit_right = 10000000
	_camera.limit_bottom = 10000000
	if reset_smoothing:
		_camera.reset_smoothing()


func _update_hud() -> void:
	if not is_instance_valid(player):
		return
	_health_bar.max_value = maxf(1.0, player.max_health)
	_health_bar.value = clampf(player.health, 0.0, player.max_health)
	var displayed_health := 0 if player.health <= 0.0 else maxi(1, roundi(player.health))
	_health_label.text = "%d / %d" % [displayed_health, roundi(player.max_health)]
	_temporary_health_label.text = "临时 +%d" % roundi(player.temporary_health) if player.temporary_health > 0.0 else ""
	if room_mode == RoomMode.HUB:
		_room_sign.set_text("初始房间")
	elif _elite_challenge_active and room_cleared:
		_room_sign.set_text("精英试炼 %d · 已完成" % room_number)
	elif _elite_challenge_active and _wave_transitioning:
		_room_sign.set_text("精英试炼 %d · 第%d/%d波准备" % [room_number, _pending_wave_number, _total_waves])
	elif _elite_challenge_active:
		_room_sign.set_text("精英试炼 %d · 第%d/%d波" % [room_number, _current_wave, _total_waves])
	elif room_cleared:
		_room_sign.set_text("战斗房间 %d · 已完成" % room_number)
	elif _wave_transitioning:
		_room_sign.set_text("战斗房间 %d · 第%d/%d波准备" % [room_number, _pending_wave_number, _total_waves])
	else:
		_room_sign.set_text("战斗房间 %d · 第%d/%d波" % [room_number, _current_wave, _total_waves])
	for currency_id in [&"silver", &"gold", &"diamond"]:
		var value_label := _currency_value_labels.get(currency_id) as Label
		if is_instance_valid(value_label):
			value_label.text = str(GameState.get_currency(currency_id))
	if not current_weapon.is_empty() and is_instance_valid(_weapon_name_label):
		var rarity := StringName(current_weapon.get("rarity", &"C"))
		var rarity_color := WeaponCatalog.rarity_color(rarity)
		_weapon_name_label.text = WeaponCatalog.display_label(current_weapon)
		_weapon_name_label.add_theme_color_override("font_color", rarity_color)
		var texture_path := String(current_weapon.get("texture_path", ""))
		if texture_path != _displayed_weapon_texture_path:
			_displayed_weapon_texture_path = texture_path
			_weapon_icon.texture = _make_weapon_display_texture(texture_path)
		_weapon_icon.modulate = Color.WHITE
	var left_skill := GameState.get_equipped_skill(&"left")
	var right_skill := GameState.get_equipped_skill(&"right")
	_left_button.set_display_text("【左看】%s\n%s" % [GameState.skill_display_name(left_skill), _skill_status_text(left_skill)])
	_right_button.set_display_text("【右看】%s\n%s" % [GameState.skill_display_name(right_skill), _skill_status_text(right_skill)])
	_clench_button.set_display_text("【咬牙】\n交互")
	var left_state := _skill_visual_state(left_skill)
	var right_state := _skill_visual_state(right_skill)
	_left_button.set_visual_state(float(left_state.get("remaining", 0.0)), float(left_state.get("total", 0.0)), bool(left_state.get("active", false)))
	_right_button.set_visual_state(float(right_state.get("remaining", 0.0)), float(right_state.get("total", 0.0)), bool(right_state.get("active", false)))
	_clench_button.set_visual_state(0.0, 0.0, false)


func _make_weapon_display_texture(texture_path: String) -> Texture2D:
	if texture_path.is_empty():
		return null
	var source := load(texture_path) as Texture2D
	if source == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	var source_size := source.get_size()
	var crop_width := source_size.x * 0.38
	atlas.region = Rect2((source_size.x - crop_width) * 0.5, 0.0, crop_width, source_size.y)
	return atlas


func _skill_status_text(skill_id: StringName) -> String:
	match skill_id:
		&"skill_1":
			return "冷却 %.1f秒" % _skill_one_cooldown if _skill_one_cooldown > 0.0 else "冷却完毕"
		&"skill_3":
			if _skill_three_active > 0.0:
				return "持续 %.1f秒" % _skill_three_active
			return "冷却 %.1f秒" % _skill_three_cooldown if _skill_three_cooldown > 0.0 else "冷却完毕"
		&"skill_bloodlust":
			if _bloodlust_active > 0.0:
				return "持续 %.1f秒" % _bloodlust_active
			return "冷却 %.1f秒" % _bloodlust_cooldown if _bloodlust_cooldown > 0.0 else "冷却完毕"
		&"skill_companion":
			if is_instance_valid(skill_companion):
				return "仆从在场 · %.0f血" % skill_companion.health
			return "冷却 %.1f秒" % _companion_cooldown if _companion_cooldown > 0.0 else "冷却完毕"
		&"skill_teleport":
			return "冷却 %.1f秒" % _teleport_cooldown if _teleport_cooldown > 0.0 else "冷却完毕"
		&"skill_harden":
			if _harden_active > 0.0:
				return "持续 %.1f秒" % _harden_active
			return "冷却 %.1f秒" % _harden_cooldown if _harden_cooldown > 0.0 else "冷却完毕"
	return "未配置"


func _skill_visual_state(skill_id: StringName) -> Dictionary:
	match skill_id:
		&"skill_1":
			return {"remaining": _skill_one_cooldown, "total": SKILL_ONE_COOLDOWN, "active": false}
		&"skill_3":
			return {"remaining": _skill_three_cooldown, "total": SKILL_THREE_COOLDOWN, "active": _skill_three_active > 0.0}
		&"skill_bloodlust":
			return {"remaining": _bloodlust_cooldown, "total": BLOODLUST_COOLDOWN, "active": _bloodlust_active > 0.0}
		&"skill_companion":
			return {"remaining": _companion_cooldown, "total": COMPANION_COOLDOWN, "active": is_instance_valid(skill_companion)}
		&"skill_teleport":
			return {"remaining": _teleport_cooldown, "total": GameState.get_teleport_cooldown(), "active": false}
		&"skill_harden":
			return {"remaining": _harden_cooldown, "total": HARDEN_COOLDOWN, "active": _harden_active > 0.0}
	return {"remaining": 0.0, "total": 0.0, "active": false}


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
	if is_instance_valid(_introduction_menu) and _introduction_menu.visible:
		return
	if is_instance_valid(_workbench_menu) and _workbench_menu.visible:
		_workbench_menu.close_menu()
	if is_instance_valid(_skill_terminal_menu) and _skill_terminal_menu.visible:
		_skill_terminal_menu.close_menu()
	get_tree().paused = true
	_pause_overlay.visible = true
	_release_ui_focus()
	_set_pause_nav_index(0)


func _toggle_pause_menu() -> void:
	if is_instance_valid(_introduction_menu) and _introduction_menu.visible:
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


func _show_first_run_introduction() -> void:
	if not is_instance_valid(_introduction_menu):
		return
	get_tree().paused = true
	player.movement_input = Vector2.ZERO
	_introduction_menu.open_first_run()


func _show_game_guide() -> void:
	if not is_instance_valid(_introduction_menu):
		return
	get_tree().paused = true
	player.movement_input = Vector2.ZERO
	_introduction_menu.open_guide()


func _on_introduction_completed(handedness: String, input_mode: String, difficulty: String) -> void:
	GameState.complete_onboarding(handedness, input_mode, difficulty)
	get_tree().paused = false
	_apply_persistent_stats(true)
	_show_message("引导设置已保存。准备好后，靠近传送门并【咬牙】开始冒险。", 4.0)


func _on_introduction_closed() -> void:
	get_tree().paused = is_instance_valid(_pause_overlay) and _pause_overlay.visible
	_show_message("已关闭《冒险指南》。", 1.5)


func _release_ui_focus() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus_owner):
		focus_owner.release_focus()


func _return_home_from_pause() -> void:
	_hide_pause_menu()
	_enter_hub("已从暂停菜单返回初始房间。")


func _exit_to_host() -> void:
	if not HeadsetBridge.request_exit_to_host():
		get_tree().quit()


func _on_viewport_size_changed() -> void:
	# 房间是独立的正方形世界空间，不随窗口/平板安全区改变尺寸；这里只重排UI。
	# 否则Android旋转或窗口调整会把900像素初始房重新拉回一个大矩形。
	if is_instance_valid(player):
		player.room_bounds = room_rect
	_apply_safe_area()
	_refresh_room_visual()
	_update_camera_limits(true)
	queue_redraw()
