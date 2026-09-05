class_name GrayboxJoystick
extends Control

## 浮动轮盘覆盖屏幕下半部：手指只要落在所选手一侧，轮盘中心就会
## 自动移动到触点，而不要求玩家准确按中固定圆盘。
var output_vector := Vector2.ZERO
var deadzone := 0.12
var visual_diameter := 180.0
var handedness := "left"

var _touch_index := -1
var _mouse_active := false
var _active_center := Vector2.ZERO
var _has_active_center := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	queue_redraw()


func configure_layout(new_handedness: String, diameter: float) -> void:
	var resolved_handedness := "right" if new_handedness == "right" else "left"
	var resolved_diameter := clampf(diameter, 140.0, 260.0)
	var layout_changed := handedness != resolved_handedness or not is_equal_approx(visual_diameter, resolved_diameter)
	handedness = resolved_handedness
	visual_diameter = resolved_diameter
	if layout_changed:
		reset_position()


func preferred_center() -> Vector2:
	var radius := visual_diameter * 0.5
	var x := size.x - 24.0 - radius if handedness == "right" else 24.0 + radius
	return Vector2(x, size.y - 30.0 - radius)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1 and _can_begin_at(event.position):
			_touch_index = event.index
			_begin_stick(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_release_stick()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_stick(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _can_begin_at(event.position):
				_mouse_active = true
				_begin_stick(event.position)
				accept_event()
		elif _mouse_active:
			_mouse_active = false
			_release_stick()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		_update_stick(event.position)
		accept_event()


func _can_begin_at(local_position: Vector2) -> bool:
	# 顶部HUD区域不接管触摸；所选手的半屏均可唤出轮盘。
	if local_position.y < size.y * 0.42:
		return false
	return local_position.x >= size.x * 0.5 if handedness == "right" else local_position.x <= size.x * 0.5


func _begin_stick(local_position: Vector2) -> void:
	var radius := visual_diameter * 0.5
	var min_x := radius + 10.0
	var max_x := size.x - radius - 10.0
	if handedness == "left":
		max_x = minf(max_x, size.x * 0.5 - 10.0)
	else:
		min_x = maxf(min_x, size.x * 0.5 + 10.0)
	_active_center = Vector2(
		clampf(local_position.x, min_x, max_x),
		clampf(local_position.y, radius + 10.0, size.y - radius - 10.0)
	)
	_has_active_center = true
	_update_stick(local_position)


func _update_stick(local_position: Vector2) -> void:
	var center := _active_center if _has_active_center else preferred_center()
	var radius: float = maxf(1.0, visual_diameter * 0.5 - 18.0)
	output_vector = ((local_position - center) / radius).limit_length(1.0)
	if output_vector.length() < deadzone:
		output_vector = Vector2.ZERO
	queue_redraw()


func _release_stick() -> void:
	# 松手只让角色停下，轮盘留在刚才的位置，方便同一只手再次落下。
	output_vector = Vector2.ZERO
	queue_redraw()


func reset_position() -> void:
	# 仅由打开游戏、进入房间/初始房间或切换左右手布局时调用。
	_touch_index = -1
	_mouse_active = false
	output_vector = Vector2.ZERO
	_has_active_center = false
	queue_redraw()


func _draw() -> void:
	var center := _active_center if _has_active_center else preferred_center()
	var radius: float = visual_diameter * 0.5 - 8.0
	draw_circle(center, radius, Color(0.08, 0.11, 0.17, 0.72))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.55, 0.69, 0.86, 0.75), 4.0, true)
	var handle_position := center + output_vector * (radius - 34.0)
	draw_circle(handle_position, 31.0, Color(0.34, 0.64, 0.95, 0.92))
	draw_circle(handle_position, 31.0, Color.WHITE, false, 3.0, true)
