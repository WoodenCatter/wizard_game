extends Node2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	sprite.animation_finished.connect(queue_free)


func configure(start_position: Vector2, end_position: Vector2) -> void:
	var direction := end_position - start_position
	global_position = (start_position + end_position) * 0.5
	rotation = direction.angle()
	var horizontal_scale := maxf(0.15, direction.length() / 220.0)
	scale = Vector2(horizontal_scale, 0.72)
	sprite.play(&"fire")
