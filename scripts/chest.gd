class_name GrayboxChest
extends Node2D

var locked := true
var opened := false
var _sprite: Sprite2D
var _animation_player: AnimationPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sprite = get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	_animation_player = get_node_or_null("VisualRoot/AnimationPlayer") as AnimationPlayer


func unlock() -> void:
	if opened:
		return
	locked = false
	queue_redraw()


func try_open() -> bool:
	if locked or opened:
		return false
	opened = true
	if is_instance_valid(_animation_player) and _animation_player.has_animation("open"):
		_animation_player.play("open")
	queue_redraw()
	return true


func _draw() -> void:
	if is_instance_valid(_sprite) and _sprite.texture != null:
		return
	draw_ellipse(Vector2(0.0, 18.0), 43.0, 13.0, Color(0.0, 0.0, 0.0, 0.3))
	if opened:
		draw_rect(Rect2(-38.0, -2.0, 76.0, 39.0), Color("#6f4428"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-40.0, -8.0), Vector2(31.0, -31.0),
			Vector2(38.0, -19.0), Vector2(-33.0, 4.0),
		]), Color("#a96b35"))
		draw_rect(Rect2(-6.0, 4.0, 12.0, 15.0), Color("#f2c14e"))
		return

	var body_color := Color("#87512e") if locked else Color("#b97835")
	draw_rect(Rect2(-40.0, -6.0, 80.0, 43.0), body_color)
	draw_rect(Rect2(-40.0, -19.0, 80.0, 24.0), body_color.lightened(0.12))
	draw_line(Vector2(-40.0, 4.0), Vector2(40.0, 4.0), Color("#40291f"), 4.0)
	draw_rect(Rect2(-7.0, -2.0, 14.0, 18.0), Color("#e6ad3c"))
	if locked:
		draw_circle(Vector2.ZERO, 53.0, Color(0.95, 0.28, 0.32, 0.08))
		draw_circle(Vector2.ZERO, 53.0, Color("#e75b66"), false, 3.0, true)
		draw_string(ThemeDB.fallback_font, Vector2(-25.0, -34.0), "未解锁", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("#ff9a9f"))
	else:
		draw_circle(Vector2.ZERO, 53.0, Color(0.35, 0.95, 0.55, 0.09))
		draw_circle(Vector2.ZERO, 53.0, Color("#6ee797"), false, 3.0, true)
		draw_string(ThemeDB.fallback_font, Vector2(-30.0, -34.0), "可以开启", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("#9ff0af"))
