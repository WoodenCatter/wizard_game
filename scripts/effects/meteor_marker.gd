class_name MeteorMarker
extends Node2D

const EFFECT_TEXTURE := preload("res://assets/effects/weapons/meteor_effects_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")

var radius := 90.0
var delay := 0.8
var elapsed := 0.0
var _resolve_callback := Callable()
var _impacting := false
var _sprite: AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(EFFECT_TEXTURE, [
		{"name": &"fall", "speed": 8.0, "loop": false},
		{"name": &"impact", "speed": 12.0, "loop": false},
	], 6)
	_sprite.scale = Vector2.ONE * 0.22
	_sprite.play(&"fall")
	_sprite.speed_scale = 0.75 / maxf(0.1, delay)
	add_child(_sprite)
	_run()


func configure(world_position: Vector2, effect_radius: float, effect_delay: float, callback: Callable) -> void:
	global_position = world_position
	radius = effect_radius
	delay = effect_delay
	_resolve_callback = callback
	queue_redraw()


func _process(delta: float) -> void:
	if not _impacting:
		elapsed = minf(delay, elapsed + delta)
		var progress := clampf(elapsed / maxf(0.01, delay), 0.0, 1.0)
		if is_instance_valid(_sprite):
			_sprite.position = Vector2(-radius * 1.45, -radius * 1.75).lerp(Vector2.ZERO, progress)
	queue_redraw()


func _run() -> void:
	await get_tree().create_timer(delay, false).timeout
	_impacting = true
	if is_instance_valid(_sprite):
		_sprite.position = Vector2.ZERO
		_sprite.rotation = 0.0
		_sprite.scale = Vector2.ONE * clampf(radius / 360.0, 0.22, 0.34)
		_sprite.speed_scale = 1.0
		_sprite.play(&"impact")
	if _resolve_callback.is_valid():
		_resolve_callback.call(global_position, radius)
	queue_redraw()
	await get_tree().create_timer(0.50, false).timeout
	queue_free()


func _draw() -> void:
	if _impacting:
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.30, 0.06, 0.20))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color("#fff1a8"), 5.0, true)
		return
	var progress := clampf(elapsed / maxf(0.01, delay), 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(1.0, 0.22, 0.08, 0.08 + 0.12 * progress))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color("#ff754f"), 3.0 + 2.0 * progress, true)
