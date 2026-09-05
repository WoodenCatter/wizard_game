extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state := root.get_node_or_null("GameState")
	if state == null:
		_fail("GameState未加载。")
		return
	state.reset_save_data()
	if not state.needs_onboarding() or state.get_highest_room() != 0:
		_fail("新存档没有进入首次引导状态，或最深房间没有清零。")
		return
	state.complete_onboarding("right", "headset", "easy")
	if state.needs_onboarding() or state.get_setting(&"handedness") != "right" or state.get_setting(&"input_mode") != "headset":
		_fail("首次引导选择没有保存。")
		return
	if not state.is_skill_unlocked(&"skill_harden") or state.get_upgrade_level(&"skill_harden") < 3 or state.get_upgrade_level(&"max_health") < 5:
		_fail("简单难度没有发放预期的技能与属性起步成长。")
		return
	state.record_room_reached(6)
	state.record_room_reached(3)
	if state.get_highest_room() != 6:
		_fail("最深房间记录会被较浅房间覆盖。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	if main._introduction_menu == null or main._room_sign == null or main._message_panel == null:
		_fail("首次引导、悬挂房间木牌或常驻提示框没有创建。")
		return
	for ready_skill in [&"skill_1", &"skill_3", &"skill_bloodlust", &"skill_companion", &"skill_teleport", &"skill_harden"]:
		if main._skill_status_text(ready_skill) != "冷却完毕":
			_fail("技能冷却完成后的状态文案不正确：%s" % String(ready_skill))
			return
	main._introduction_menu.open_first_run()
	main._introduction_menu._step = 4
	var handedness_before: String = main._introduction_menu._draft_handedness
	main._introduction_menu.handle_action(2)
	if main._introduction_menu._step != 4 or main._introduction_menu._draft_handedness == handedness_before:
		_fail("首次设置页的咬牙没有只切换当前选择。")
		return
	main._introduction_menu.handle_action(0)
	if main._introduction_menu._step != 3:
		_fail("首次设置页左看没有返回上一步。")
		return
	main._introduction_menu.handle_action(1)
	main._introduction_menu.handle_action(1)
	if main._introduction_menu._step != 5:
		_fail("首次设置页右看没有进入下一步。")
		return
	main._introduction_menu._step = 7
	main._introduction_menu.handle_action(0)
	if main._introduction_menu._step != 6:
		_fail("确认页左看没有返回难度选择。")
		return
	main._introduction_menu._step = 7
	main._introduction_menu.handle_action(2)
	if main._introduction_menu._step != 0:
		_fail("确认页咬牙没有从冒险指南第一页重新开始。")
		return
	main._introduction_menu.visible = false
	if main.joystick.handedness != "right" or main._left_button.anchor_left != 0.0 or main._right_button.anchor_left != 1.0:
		_fail("耳机模式没有把两个技能按钮放到屏幕左右两侧。")
		return
	var floating_touch := Vector2(main.joystick.size.x * 0.76, main.joystick.size.y * 0.72)
	main.joystick._begin_stick(floating_touch)
	if not main.joystick._active_center.is_equal_approx(floating_touch):
		_fail("浮动轮盘没有移动到玩家按下的位置。")
		return
	main.joystick._update_stick(floating_touch + Vector2(60.0, 0.0))
	if main.joystick.output_vector.x <= 0.1:
		_fail("浮动轮盘移动后没有产生正确方向。")
		return
	main.joystick._release_stick()
	if not main.joystick._has_active_center or not main.joystick.output_vector.is_zero_approx():
		_fail("轮盘松手后没有停留在最后位置，或角色没有停止移动。")
		return
	main.joystick.reset_position()
	if main.joystick._has_active_center:
		_fail("进入新房间时轮盘没有复位到所选手一侧。")
		return
	if not main.room_visual.has_method("monument_position") or not main.room_visual.has_method("guide_sign_position"):
		_fail("初始房间缺少纪念碑或悬浮冒险指南。")
		return
	if main.room_visual.monument_position().x <= main.room_rect.get_center().x or not main.room_visual.guide_sign_position().is_equal_approx(main.room_rect.get_center()):
		_fail("纪念碑或冒险指南没有放到新的初始房间位置。")
		return
	if not main.player.global_position.is_equal_approx(main.room_visual.hub_player_spawn_position()):
		_fail("玩家没有在两座法阵之间复活。")
		return
	var monument_sprite := main.room_visual.get_node_or_null("GeneratedRoomArt/Monument/PropSprite") as Sprite2D
	var guide_sprite := main.room_visual.get_node_or_null("GeneratedRoomArt/GuideSign/PropSprite") as Sprite2D
	if monument_sprite == null or monument_sprite.texture == null or guide_sprite == null or guide_sprite.texture == null:
		_fail("纪念碑或悬浮冒险指南贴图没有接入独立节点。")
		return
	if not is_equal_approx(guide_sprite.texture.get_height() * guide_sprite.scale.y, 89.0):
		_fail("悬浮冒险指南没有缩小到初版显示高度的一半。")
		return
	var weapon_panel := main._safe_ui_root.get_node_or_null("WeaponHUDPanel") as Panel
	var message_style := main._message_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if weapon_panel == null or not is_equal_approx(main._message_panel.size.x, weapon_panel.size.x) or main._message_panel.size.y <= weapon_panel.size.y:
		_fail("右上提示框没有与法杖框保持同宽并纵向加长。")
		return
	var weapon_style := weapon_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if message_style == null or weapon_style == null or not is_equal_approx(message_style.bg_color.a, 0.60) or not is_equal_approx(weapon_style.bg_color.a, 0.60):
		_fail("提示框与法杖框背景透明度没有统一为60%。")
		return
	main.player.health = 0.2
	main._update_hud()
	if not main._health_label.text.begins_with("1 /"):
		_fail("玩家仍存活但血量取整为0时，血条没有显示为1。")
		return
	var bci_color_cases := {
		"look_left": Color("#63dfff"),
		"look_right": Color("#dd72ff"),
		"clench": Color("#ffc45c"),
	}
	for action_name in bci_color_cases:
		main._on_bci_classification_received(action_name, -1, 1.0, 0, 0, 0, "test", "inputds_bci")
		main._update_bci_status()
		if main._bci_result_text != "识别到  %s" % main._bci_action_display_name(action_name) or "%" in main._bci_result_text:
			_fail("脑电动作提示仍显示虚假置信度，或提示文案不正确。")
			return
		if not main._bci_status_label.get_theme_color("font_color").is_equal_approx(bci_color_cases[action_name]):
			_fail("脑电动作提示没有使用对应按键的颜色。")
			return
	for removed_option in [&"show_test_buttons", &"min_confidence", &"music_volume", &"sfx_volume"]:
		if main._accessibility_menu.OPTIONS.has(removed_option):
			_fail("游戏设置仍显示已经移除或暂时隐藏的选项：%s" % String(removed_option))
			return
	main._introduction_menu.open_first_run()
	main._introduction_menu._draft_handedness = "left"
	main._introduction_menu._draft_input_mode = "two_hands"
	main._introduction_menu._draft_difficulty = "normal"
	main._introduction_menu._step = 7
	main._introduction_menu.handle_action(1)
	if main._introduction_menu.visible or state.get_setting(&"handedness") != "left" or state.get_setting(&"input_mode") != "two_hands":
		_fail("确认页右看没有保存选择并进入游戏。")
		return
	print("STAGE15_ACCESSIBILITY_ONBOARDING_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE15_ACCESSIBILITY_ONBOARDING_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
