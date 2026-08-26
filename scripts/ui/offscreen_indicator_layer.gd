class_name OffscreenIndicatorLayer
extends Control

const EDGE_MARGIN := 58.0
const VISIBILITY_PADDING := 14.0

var _world_targets: Array[Dictionary] = []
var _indicator_entries: Array[Dictionary] = []
var _elapsed := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	queue_redraw()


func set_world_targets(targets: Array[Dictionary]) -> void:
	_world_targets = targets.duplicate(true)
	_rebuild_entries()
	queue_redraw()


func get_indicator_entries() -> Array[Dictionary]:
	return _indicator_entries.duplicate(true)


func world_to_screen(world_position: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world_position


func _process(delta: float) -> void:
	_elapsed += delta
	if not _world_targets.is_empty():
		_rebuild_entries()
		queue_redraw()


func _rebuild_entries() -> void:
	_indicator_entries.clear()
	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	var visible_rect := Rect2(
		Vector2.ONE * VISIBILITY_PADDING,
		viewport_size - Vector2.ONE * VISIBILITY_PADDING * 2.0
	)
	var center := viewport_size * 0.5
	var edge_half_size := center - Vector2.ONE * EDGE_MARGIN
	for target in _world_targets:
		var screen_position := world_to_screen(Vector2(target.get("position", Vector2.ZERO)))
		if visible_rect.has_point(screen_position):
			continue
		var direction := screen_position - center
		if direction.is_zero_approx():
			direction = Vector2.RIGHT
		direction = direction.normalized()
		var horizontal_scale := edge_half_size.x / maxf(0.0001, absf(direction.x))
		var vertical_scale := edge_half_size.y / maxf(0.0001, absf(direction.y))
		var edge_position := center + direction * minf(horizontal_scale, vertical_scale)
		_indicator_entries.append({
			"kind": StringName(target.get("kind", &"enemy")),
			"position": edge_position,
			"direction": direction,
			"world_position": Vector2(target.get("position", Vector2.ZERO)),
		})


func _draw() -> void:
	var pulse := 0.88 + sin(_elapsed * 4.2) * 0.12
	for entry in _indicator_entries:
		var kind := StringName(entry.get("kind", &"enemy"))
		var edge_position := Vector2(entry.get("position", Vector2.ZERO))
		var direction := Vector2(entry.get("direction", Vector2.RIGHT)).normalized()
		var color := Color(1.0, 0.18, 0.22, pulse) if kind == &"enemy" else Color(1.0, 0.76, 0.18, pulse)
		_draw_direction_arrow(edge_position, direction, color)
		var icon_center := edge_position - direction * 29.0
		if kind == &"chest":
			_draw_chest_icon(icon_center, color)
		else:
			_draw_skull_icon(icon_center, color)


func _draw_direction_arrow(tip: Vector2, direction: Vector2, color: Color) -> void:
	var base_center := tip - direction * 18.0
	var perpendicular := direction.orthogonal() * 8.0
	draw_colored_polygon(PackedVector2Array([tip, base_center + perpendicular, base_center - perpendicular]), color)
	draw_polyline(PackedVector2Array([tip, base_center + perpendicular, base_center - perpendicular, tip]), Color(0.05, 0.03, 0.06, color.a), 2.0, true)


func _draw_skull_icon(center: Vector2, color: Color) -> void:
	draw_circle(center, 17.0, Color(0.025, 0.02, 0.035, 0.92))
	draw_circle(center + Vector2(0.0, -2.0), 13.0, color)
	draw_rect(Rect2(center + Vector2(-8.0, 7.0), Vector2(16.0, 8.0)), color)
	draw_circle(center + Vector2(-4.5, -3.0), 3.0, Color("#21070b"))
	draw_circle(center + Vector2(4.5, -3.0), 3.0, Color("#21070b"))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, 1.0),
		center + Vector2(-2.5, 5.0),
		center + Vector2(2.5, 5.0),
	]), Color("#21070b"))
	for tooth_x in [-5.0, 0.0, 5.0]:
		draw_line(center + Vector2(tooth_x, 8.0), center + Vector2(tooth_x, 14.0), Color("#4b1017"), 1.5, true)


func _draw_chest_icon(center: Vector2, color: Color) -> void:
	draw_circle(center, 18.0, Color(0.025, 0.02, 0.035, 0.92))
	draw_rect(Rect2(center + Vector2(-13.0, -4.0), Vector2(26.0, 16.0)), Color("#9c4f22"))
	draw_rect(Rect2(center + Vector2(-13.0, -10.0), Vector2(26.0, 9.0)), Color("#c8732d"))
	draw_line(center + Vector2(-13.0, -1.0), center + Vector2(13.0, -1.0), color, 3.0, true)
	draw_rect(Rect2(center + Vector2(-3.0, -3.0), Vector2(6.0, 9.0)), color)
	draw_rect(Rect2(center + Vector2(-13.0, -10.0), Vector2(26.0, 22.0)), Color(0.08, 0.04, 0.02, 0.9), false, 2.0)
