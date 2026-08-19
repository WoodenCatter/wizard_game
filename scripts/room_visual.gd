class_name GrayboxRoomVisual
extends Node2D

var room_rect := Rect2(80.0, 100.0, 1120.0, 520.0)
var is_hub := true
var doors_open := true
var _floor_sprite: Sprite2D
var _wall_sprite: Sprite2D
var _workbench_sprite: Sprite2D
var _left_door_sprite: Sprite2D
var _right_door_sprite: Sprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_floor_sprite = get_node_or_null("ArtRoot/FloorSprite") as Sprite2D
	_wall_sprite = get_node_or_null("ArtRoot/WallSprite") as Sprite2D
	_workbench_sprite = get_node_or_null("ArtRoot/WorkbenchSprite") as Sprite2D
	_left_door_sprite = get_node_or_null("ArtRoot/LeftDoorSprite") as Sprite2D
	_right_door_sprite = get_node_or_null("ArtRoot/RightDoorSprite") as Sprite2D
	queue_redraw()


func configure(bounds: Rect2, hub: bool, open: bool) -> void:
	room_rect = bounds
	is_hub = hub
	doors_open = open
	queue_redraw()


func workbench_position() -> Vector2:
	return Vector2(room_rect.get_center().x - 120.0, room_rect.get_center().y)


func right_door_position() -> Vector2:
	return Vector2(room_rect.end.x - 20.0, room_rect.get_center().y)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color("#111724"))
	var has_floor_art := is_instance_valid(_floor_sprite) and _floor_sprite.texture != null
	var has_wall_art := is_instance_valid(_wall_sprite) and _wall_sprite.texture != null
	if not has_floor_art:
		draw_rect(room_rect, Color("#252e3d"))
		for x in range(int(room_rect.position.x), int(room_rect.end.x), 64):
			draw_line(Vector2(x, room_rect.position.y), Vector2(x, room_rect.end.y), Color(0.2, 0.25, 0.33, 0.35), 1.0)
		for y in range(int(room_rect.position.y), int(room_rect.end.y), 64):
			draw_line(Vector2(room_rect.position.x, y), Vector2(room_rect.end.x, y), Color(0.2, 0.25, 0.33, 0.35), 1.0)
	if not has_wall_art:
		draw_rect(room_rect, Color("#64748b"), false, 10.0)
	_draw_door(false)
	_draw_door(true)
	if is_hub and (not is_instance_valid(_workbench_sprite) or _workbench_sprite.texture == null):
		_draw_workbench()


func _draw_door(is_right: bool) -> void:
	var door_sprite := _right_door_sprite if is_right else _left_door_sprite
	if is_instance_valid(door_sprite) and door_sprite.texture != null:
		return
	var x := room_rect.end.x - 9.0 if is_right else room_rect.position.x - 13.0
	var center_y := room_rect.get_center().y
	var door_rect := Rect2(x, center_y - 58.0, 22.0, 116.0)
	var color := Color("#57c785") if doors_open else Color("#b44755")
	draw_rect(door_rect, color)
	if not doors_open:
		for bar_index in range(3):
			var bar_x := door_rect.position.x + 4.0 + float(bar_index) * 7.0
			draw_line(Vector2(bar_x, door_rect.position.y), Vector2(bar_x, door_rect.end.y), Color("#f1b65b"), 3.0)


func _draw_workbench() -> void:
	var center := workbench_position()
	draw_rect(Rect2(center - Vector2(64.0, 28.0), Vector2(128.0, 56.0)), Color("#8b5e3c"))
	draw_rect(Rect2(center - Vector2(72.0, 35.0), Vector2(144.0, 16.0)), Color("#c28a57"))
	draw_circle(center + Vector2(34.0, -34.0), 12.0, Color("#6ee7f5"))
	draw_string(ThemeDB.fallback_font, center + Vector2(-48.0, 56.0), "升级工作台", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color("#f7e6c4"))
