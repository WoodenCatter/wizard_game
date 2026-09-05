extends SceneTree

var _received_actions: Array = []


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state := root.get_node_or_null("GameState")
	var bridge := root.get_node_or_null("HeadsetBridge")
	var router := root.get_node_or_null("InputRouter")
	if state == null or bridge == null or router == null:
		_fail("输入自动加载节点不完整。")
		return
	router.action_received.connect(_on_action_received)

	router.submit_test_action(router.ActionType.LOOK_LEFT, "stage4_test")
	if _received_actions.size() != 1 or int(_received_actions[-1]) != router.ActionType.LOOK_LEFT:
		_fail("测试按键没有立即转发左看动作。")
		return

	var before_external := _received_actions.size()
	if not bridge.submit_external_classification({"action": "clench", "confidence": 0.20, "event_id": "stage4-host-approved"}):
		_fail("游戏端错误地用第二套置信度门槛拒绝了宿主已确认的动作。")
		return
	if not bridge.submit_external_classification({"action": "clench", "class_id": 1, "confidence": 0.91, "event_id": "stage4-valid", "source": "inputds_test"}):
		_fail("有效的宿主分类结果没有被接收。")
		return
	if _received_actions.size() != before_external + 2 or int(_received_actions[-1]) != router.ActionType.CLENCH:
		_fail("宿主动作名没有正确映射为咬牙动作。")
		return
	if bridge.submit_external_classification({"action": "clench", "confidence": 0.99, "event_id": "stage4-valid"}):
		_fail("重复 event_id 没有被过滤。")
		return
	if bridge.submit_host_classification_json("not-json"):
		_fail("无效宿主 JSON 没有被拒绝。")
		return

	state.set_setting(&"handedness", "right")
	state.set_setting(&"joystick_scale", 1.2)
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	if main.joystick.handedness != "right" or not is_equal_approx(main.joystick.visual_diameter, 216.0) or main.joystick.preferred_center().x <= main.joystick.size.x * 0.5:
		_fail("右手布局或 120% 轮盘大小没有应用。")
		return
	if not main._left_button.visible or not main._right_button.visible or not main._clench_button.visible:
		_fail("屏幕动作按钮没有保持常驻显示。")
		return

	main._enter_combat_room(1)
	var moving_enemy = main.enemies[0]
	var attacking_enemy = main.enemies[1]
	moving_enemy.global_position = main.player.global_position + Vector2(180.0, 0.0)
	attacking_enemy.global_position = main.player.global_position + Vector2(5.0, 0.0)
	attacking_enemy._attack_timer = 0.0
	var moving_position_before: Vector2 = Vector2(moving_enemy.global_position)
	var attacking_position_before: Vector2 = Vector2(attacking_enemy.global_position)
	var health_before: float = float(main.player.health)
	main._show_pause_menu()
	if not paused or main._pause_nav_index != 0:
		_fail("暂停菜单没有正确进入三动作导航状态。")
		return
	if main.can_process() or moving_enemy.can_process() or attacking_enemy.can_process() or main.player.can_process():
		_fail("暂停后仍有战斗节点处于可处理状态。")
		return
	await create_timer(1.15, true).timeout
	if not moving_enemy.global_position.is_equal_approx(moving_position_before) or not attacking_enemy.global_position.is_equal_approx(attacking_position_before):
		_fail("暂停后怪物仍然发生了移动。")
		return
	if not is_equal_approx(main.player.health, health_before):
		_fail("暂停后怪物仍然攻击了玩家。")
		return
	for pause_button in main._pause_nav_buttons:
		if pause_button.focus_mode != Control.FOCUS_NONE:
			_fail("暂停按钮仍持有原生键盘焦点，Space 可能产生双重操作。")
			return
	router.submit_action(router.ActionType.LOOK_RIGHT, "stage4_pause")
	if main._pause_nav_index != 1:
		_fail("右看没有移动暂停菜单选项。")
		return
	router.submit_action(router.ActionType.CLENCH, "stage4_pause")
	if not main._accessibility_menu.visible or not paused:
		_fail("咬牙没有在保持暂停时打开无障碍设置页。")
		return

	main._accessibility_menu._selected_index = main._accessibility_menu.OPTIONS.find(&"joystick_deadzone")
	var selected_before: int = int(main._accessibility_menu._selected_index)
	var deadzone_before := float(state.get_setting(&"joystick_deadzone"))
	router.submit_action(router.ActionType.CLENCH, "stage4_settings")
	if main._accessibility_menu._selected_index != selected_before:
		_fail("设置页确认后错误地跳回了第一个选项。")
		return
	if is_equal_approx(float(state.get_setting(&"joystick_deadzone")), deadzone_before):
		_fail("设置页咬牙没有修改当前选项。")
		return
	main._accessibility_menu.close_menu()
	main._hide_pause_menu()

	print("STAGE4_SMOKE_TEST_OK")
	quit(0)


func _on_action_received(action_type: int, _source: String, _captured_at_msec: int, _confidence: float) -> void:
	_received_actions.append(action_type)


func _fail(message: String) -> void:
	push_error("STAGE4_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
