extends Node

enum ActionType {
	LOOK_LEFT,
	LOOK_RIGHT,
	CLENCH,
}

## 游戏只接收这里发出的最终动作。测试按键和 inputds 宿主识别结果
## 都先经过 HeadsetBridge，因此战斗逻辑不依赖蓝牙或模型实现。
signal action_received(action_type: ActionType, source: String, captured_at_msec: int, confidence: float)
signal pause_requested


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func submit_action(action_type: ActionType, source: String = "external", confidence: float = 1.0) -> void:
	action_received.emit(action_type, source, Time.get_ticks_msec(), clampf(confidence, 0.0, 1.0))


func submit_test_action(action_type: ActionType, source: String = "test") -> void:
	var action_name := action_type_to_name(action_type)
	var bridge := get_node_or_null("/root/HeadsetBridge")
	if bridge != null and bridge.has_method("submit_test_action"):
		bridge.submit_test_action(action_name, source)
	else:
		submit_action(action_type, source)


func submit_classified_action(action_name: String, source: String, captured_at_msec: int, confidence: float) -> bool:
	var action_type := action_name_to_type(action_name)
	if action_type < 0:
		return false
	action_received.emit(action_type, source, captured_at_msec, clampf(confidence, 0.0, 1.0))
	return true


func action_type_to_name(action_type: ActionType) -> String:
	match action_type:
		ActionType.LOOK_LEFT: return "look_left"
		ActionType.LOOK_RIGHT: return "look_right"
		ActionType.CLENCH: return "clench"
	return "rest"


func action_name_to_type(action_name: String) -> int:
	match action_name.strip_edges().to_lower():
		"look_left": return ActionType.LOOK_LEFT
		"look_right": return ActionType.LOOK_RIGHT
		"clench": return ActionType.CLENCH
	return -1


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_Q:
			submit_test_action(ActionType.LOOK_LEFT, "keyboard")
			get_viewport().set_input_as_handled()
		KEY_E:
			submit_test_action(ActionType.LOOK_RIGHT, "keyboard")
			get_viewport().set_input_as_handled()
		KEY_SPACE:
			submit_test_action(ActionType.CLENCH, "keyboard")
			get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			pause_requested.emit()
			get_viewport().set_input_as_handled()
