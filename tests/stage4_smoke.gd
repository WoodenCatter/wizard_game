extends SceneTree

const BCI_PHASE_INDICATOR_SCRIPT := preload("res://scripts/bci_phase_indicator.gd")

var _received_actions: Array = []


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state := root.get_node_or_null("GameState")
	var bridge := root.get_node_or_null("HeadsetBridge")
	var router := root.get_node_or_null("InputRouter")
	if state == null or bridge == null or router == null:
		_fail("第四阶段自动加载节点不完整。")
		return
	router.action_received.connect(_on_action_received)

	state.set_setting(&"bci_mode", "instant")
	router.submit_test_action(router.ActionType.LOOK_LEFT, "stage4_instant")
	if _received_actions.size() != 1 or int(_received_actions[-1]) != router.ActionType.LOOK_LEFT:
		_fail("立即模式没有正确转发左看动作。")
		return

	state.set_setting(&"bci_mode", "simulated")
	if bridge.phase != "capture":
		_fail("模拟模式没有从0.8秒采集阶段开始。")
		return
	if not bridge.submit_test_action("look_right", "stage4_mock"):
		_fail("采集阶段没有记录第一个测试动作。")
		return
	if bridge.submit_test_action("clench", "stage4_mock"):
		_fail("同一轮错误地记录了第二个测试动作。")
		return
	bridge._process(0.81)
	if bridge.phase != "analyze" or _received_actions.size() != 1:
		_fail("0.8秒结束后没有进入分析阶段，或动作被过早触发。")
		return
	bridge._process(0.41)
	if bridge.phase != "capture" or _received_actions.size() != 2 or int(_received_actions[-1]) != router.ActionType.LOOK_RIGHT:
		_fail("0.4秒分析结束后没有触发已记录的右看动作。")
		return

	state.set_setting(&"min_confidence", 0.70)
	var before_external := _received_actions.size()
	if bridge.submit_external_classification({"action": "clench", "confidence": 0.69, "event_id": "stage4-low"}):
		_fail("低于置信度门槛的动作没有被拒绝。")
		return
	if not bridge.submit_external_classification({"action": "clench", "class_id": 1, "confidence": 0.91, "event_id": "stage4-valid", "source": "future_android_plugin"}):
		_fail("有效的外部分类结果没有被接收。")
		return
	if _received_actions.size() != before_external + 1 or int(_received_actions[-1]) != router.ActionType.CLENCH:
		_fail("外部动作名没有正确映射为咬牙动作。")
		return
	if bridge.submit_external_classification({"action": "clench", "confidence": 0.99, "event_id": "stage4-valid"}):
		_fail("重复event_id没有被过滤。")
		return
	if _received_actions.size() != before_external + 1:
		_fail("重复event_id造成了二次触发。")
		return
	bridge.set_external_source_active(true)
	if not bridge.notify_external_round_phase("capture", 77, 0.8) or bridge.round_id != 77:
		_fail("真实插件采集阶段通知接口没有生效。")
		return
	bridge._process(0.2)
	if not is_equal_approx(bridge.phase_remaining, 0.6):
		_fail("真实插件阶段倒计时没有更新。")
		return
	bridge.set_external_source_active(false)

	state.set_setting(&"handedness", "right")
	state.set_setting(&"joystick_scale", 1.2)
	state.set_setting(&"show_test_buttons", false)
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	if not is_equal_approx(main.joystick.anchor_left, 1.0) or not is_equal_approx(main.joystick.size.x, 216.0):
		_fail("右手布局或120%轮盘大小没有应用。")
		return
	if main._left_button.visible or main._right_button.visible or main._clench_button.visible:
		_fail("隐藏屏幕测试动作按钮设置没有生效。")
		return

	state.set_setting(&"bci_mode", "instant")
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
			_fail("暂停按钮仍持有原生键盘焦点，Space可能产生双重操作。")
			return
	router.submit_action(router.ActionType.LOOK_RIGHT, "stage4_pause")
	if main._pause_nav_index != 1:
		_fail("右看没有移动暂停菜单选项。")
		return
	router.submit_action(router.ActionType.CLENCH, "stage4_pause")
	if not main._accessibility_menu.visible:
		_fail("咬牙没有打开无障碍设置页。")
		return
	if not paused:
		_fail("打开无障碍设置页后游戏解除了暂停。")
		return
	main._accessibility_menu.navigate(3)
	var selected_before: int = int(main._accessibility_menu._selected_index)
	var bci_mode_before := String(state.get_setting(&"bci_mode"))
	var deadzone_before := float(state.get_setting(&"joystick_deadzone"))
	router.submit_action(router.ActionType.CLENCH, "stage4_settings")
	if main._accessibility_menu._selected_index != selected_before:
		_fail("设置页确认后错误地跳回了第一个选项。")
		return
	if String(state.get_setting(&"bci_mode")) != bci_mode_before or is_equal_approx(float(state.get_setting(&"joystick_deadzone")), deadzone_before):
		_fail("设置页咬牙没有修改当前选项，或错误修改了测试输入模式。")
		return
	paused = false
	main._show_accessibility_menu()
	if not paused:
		_fail("重新打开无障碍设置页时没有恢复游戏暂停。")
		return
	var accessibility_has_indicator := false
	var workbench_has_indicator := false
	for child in main._accessibility_menu.get_children():
		if child.get_script() == BCI_PHASE_INDICATOR_SCRIPT:
			accessibility_has_indicator = true
	for child in main._workbench_menu.get_children():
		if child.get_script() == BCI_PHASE_INDICATOR_SCRIPT:
			workbench_has_indicator = true
	if not accessibility_has_indicator or not workbench_has_indicator:
		_fail("设置页或工作台缺少脑电阶段提示光点。")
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
