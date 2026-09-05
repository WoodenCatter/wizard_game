extends Node2D

const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
var _authored_visual_valid := false
var _fallback_visible := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(sprite, [&"strike"], "闪电特效")
	sprite.visible = false
	if _authored_visual_valid:
		sprite.animation_finished.connect(queue_free)


func start(delay: float = 0.0) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if not is_inside_tree():
		return
	if _authored_visual_valid:
		sprite.visible = true
		sprite.play(&"strike")
	else:
		_fallback_visible = true
		queue_redraw()
		await get_tree().create_timer(0.28, false).timeout
		queue_free()


func _draw() -> void:
	if _authored_visual_valid or not _fallback_visible:
		return
	var bolt := PackedVector2Array([
		Vector2(-10.0, -92.0), Vector2(8.0, -52.0), Vector2(-4.0, -24.0),
		Vector2(12.0, 5.0), Vector2(-2.0, 44.0), Vector2(7.0, 82.0),
	])
	draw_polyline(bolt, Color("#fff1a8"), 8.0, true)
	draw_polyline(bolt, Color("#b7e8ff"), 3.0, true)
