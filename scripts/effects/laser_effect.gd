extends Node2D

const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
var _authored_visual_valid := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(sprite, [&"fire"], "普通激光特效")
	if _authored_visual_valid:
		sprite.animation_finished.connect(queue_free)


func configure(start_position: Vector2, end_position: Vector2) -> void:
	var direction := end_position - start_position
	global_position = (start_position + end_position) * 0.5
	rotation = direction.angle()
	var horizontal_scale := maxf(0.15, direction.length() / 220.0)
	scale = Vector2(horizontal_scale, 0.72)
	if _authored_visual_valid:
		sprite.play(&"fire")
	else:
		queue_redraw()
		await get_tree().create_timer(0.20, false).timeout
		queue_free()


func _draw() -> void:
	if _authored_visual_valid:
		return
	draw_line(Vector2(-110.0, 0.0), Vector2(110.0, 0.0), Color("#8deeff"), 5.0, true)
