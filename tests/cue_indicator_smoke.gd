extends SceneTree

const INDICATOR_SCRIPT := preload("res://scripts/bci_phase_indicator.gd")


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var bridge := root.get_node_or_null("HeadsetBridge")
	var state := root.get_node_or_null("GameState")
	if bridge == null or state == null:
		_fail("HeadsetBridge或GameState自动加载失败。")
		return
	state.set_setting(&"bci_mode", "instant")
	bridge.set_external_source_active(false)
	var initial_index: int = int(bridge.cue_index)
	bridge._cue_remaining = bridge.CUE_INTERVAL
	bridge._process(1.19)
	if int(bridge.cue_index) != initial_index:
		_fail("未到1.2秒时三点提示过早切换。")
		return
	bridge._process(0.02)
	var expected_index := (initial_index + 1) % 3
	if int(bridge.cue_index) != expected_index:
		_fail("超过1.2秒后三点提示没有切换到下一个点。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	var hud_indicator = main._safe_ui_root.get_node_or_null("BciCueIndicator")
	var workbench_indicator = _find_indicator(main._workbench_menu)
	var settings_indicator = _find_indicator(main._accessibility_menu)
	if hud_indicator == null or workbench_indicator == null or settings_indicator == null:
		_fail("HUD、工作台或设置页缺少三点提示。")
		return
	if hud_indicator._active_index != expected_index or workbench_indicator._active_index != expected_index or settings_indicator._active_index != expected_index:
		_fail("三个界面的亮点索引没有保持同步。")
		return

	paused = true
	bridge._cue_remaining = bridge.CUE_INTERVAL
	bridge._process(1.21)
	var paused_expected := (expected_index + 1) % 3
	if int(bridge.cue_index) != paused_expected or hud_indicator._active_index != paused_expected or workbench_indicator._active_index != paused_expected or settings_indicator._active_index != paused_expected:
		_fail("暂停时三个界面的节奏提示没有继续同步轮换。")
		return
	paused = false

	print("CUE_INDICATOR_SMOKE_TEST_OK")
	quit(0)


func _find_indicator(parent: Node) -> Node:
	for child in parent.get_children():
		if child.get_script() == INDICATOR_SCRIPT:
			return child
	return null


func _fail(message: String) -> void:
	push_error("CUE_INDICATOR_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
