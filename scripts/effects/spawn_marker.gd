class_name EnemySpawnMarker
extends Node2D

var duration := 0.5
var remaining := 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1
	add_to_group("enemy_spawn_markers")
	queue_redraw()


func configure(total_duration: float) -> void:
	duration = maxf(0.1, total_duration)
	remaining = duration
	queue_redraw()


func set_remaining(value: float) -> void:
	remaining = clampf(value, 0.0, duration)
	queue_redraw()


func _draw() -> void:
	var progress := 1.0 - remaining / duration
	var pulse := 0.5 + 0.5 * sin(progress * TAU * 3.0)
	draw_circle(Vector2.ZERO, 42.0, Color(0.95, 0.12, 0.12, 0.08 + pulse * 0.06))
	draw_arc(Vector2.ZERO, 42.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, Color("#ff5b5b"), 5.0, true)
	draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 36, Color(1.0, 0.55, 0.22, 0.72), 3.0, true)
	for spoke_index in range(6):
		var direction := Vector2.from_angle(TAU * float(spoke_index) / 6.0 + progress)
		draw_line(direction * 13.0, direction * 32.0, Color("#ff8a54"), 3.0, true)
