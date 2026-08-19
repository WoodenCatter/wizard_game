class_name GrayboxJoystick
extends Control

var output_vector := Vector2.ZERO
var deadzone := 0.12
var _touch_index := -1
var _mouse_active := false


func _ready() -> void:
	custom_minimum_size = Vector2(180.0, 180.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_update_stick(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_reset_stick()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_stick(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_active = event.pressed
		if _mouse_active:
			_update_stick(event.position)
		else:
			_reset_stick()
		accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		_update_stick(event.position)
		accept_event()


func _update_stick(local_position: Vector2) -> void:
	var center := size * 0.5
	var radius: float = maxf(1.0, minf(size.x, size.y) * 0.5 - 18.0)
	output_vector = ((local_position - center) / radius).limit_length(1.0)
	if output_vector.length() < deadzone:
		output_vector = Vector2.ZERO
	queue_redraw()


func _reset_stick() -> void:
	output_vector = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 8.0
	draw_circle(center, radius, Color(0.08, 0.11, 0.17, 0.72))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.55, 0.69, 0.86, 0.75), 4.0, true)
	var handle_position := center + output_vector * (radius - 34.0)
	draw_circle(handle_position, 31.0, Color(0.34, 0.64, 0.95, 0.92))
	draw_circle(handle_position, 31.0, Color.WHITE, false, 3.0, true)
