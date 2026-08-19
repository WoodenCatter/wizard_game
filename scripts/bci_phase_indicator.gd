class_name GrayboxBciPhaseIndicator
extends Control

var _bridge: Node
var _active_index := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(112.0, 48.0)
	_bridge = get_node_or_null("/root/HeadsetBridge")
	if is_instance_valid(_bridge):
		_active_index = int(_bridge.get("cue_index"))
		_bridge.connect("cue_index_changed", _on_cue_index_changed)
	queue_redraw()


func _draw() -> void:
	for index in range(3):
		var center := Vector2(18.0 + float(index) * 34.0, 24.0)
		var active := index == _active_index
		if active:
			draw_circle(center, 13.0, Color(1.0, 0.87, 0.30, 0.16))
			draw_circle(center, 9.0, Color("#ffe36e"))
			draw_circle(center, 9.0, Color("#fff6bd"), false, 2.0, true)
		else:
			draw_circle(center, 7.0, Color("#cbbd78"))
			draw_circle(center, 7.0, Color(1.0, 0.94, 0.63, 0.55), false, 1.5, true)


func _on_cue_index_changed(index: int) -> void:
	_active_index = clampi(index, 0, 2)
	queue_redraw()
