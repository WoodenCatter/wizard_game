class_name MeteorMarker
extends Node2D

const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const REQUIRED_ANIMATIONS: Array[StringName] = [&"fall", &"impact"]

var radius := 90.0
var delay := 0.8
var elapsed := 0.0
var _resolve_callback := Callable()
var _impacting := false
var _authored_visual_valid := false

@onready var _sprite: AnimatedSprite2D = $VisualRoot/AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(
		_sprite,
		REQUIRED_ANIMATIONS,
		"陨星法杖攻击效果"
	)
	if _authored_visual_valid:
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.position = Vector2(-radius * 1.45, -radius * 1.75)
		_sprite.scale = Vector2.ONE * 0.22
		_sprite.speed_scale = _animation_duration_at_speed_one(&"fall") / maxf(0.1, delay)
		_sprite.play(&"fall")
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
		if _authored_visual_valid:
			_sprite.position = Vector2(-radius * 1.45, -radius * 1.75).lerp(Vector2.ZERO, progress)
	queue_redraw()


func _run() -> void:
	await get_tree().create_timer(delay, false).timeout
	_impacting = true
	var impact_duration := 0.5
	if _authored_visual_valid:
		_sprite.position = Vector2.ZERO
		_sprite.rotation = 0.0
		_sprite.scale = Vector2.ONE * clampf(radius / 360.0, 0.22, 0.34)
		_sprite.speed_scale = 1.0
		_sprite.play(&"impact")
		impact_duration = _animation_duration_at_speed_one(&"impact")
	if _resolve_callback.is_valid():
		_resolve_callback.call(global_position, radius)
	queue_redraw()
	await get_tree().create_timer(maxf(0.1, impact_duration), false).timeout
	queue_free()


func _animation_duration_at_speed_one(animation_name: StringName) -> float:
	if not is_instance_valid(_sprite) or _sprite.sprite_frames == null:
		return 0.5
	var frames := _sprite.sprite_frames
	if not frames.has_animation(animation_name):
		return 0.5
	var animation_fps := frames.get_animation_speed(animation_name)
	if animation_fps <= 0.0:
		return 0.5
	var weighted_frame_count := 0.0
	for frame_index in range(frames.get_frame_count(animation_name)):
		weighted_frame_count += frames.get_frame_duration(animation_name, frame_index)
	return weighted_frame_count / animation_fps


func _draw() -> void:
	if _impacting:
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.30, 0.06, 0.20))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color("#fff1a8"), 5.0, true)
		return
	var progress := clampf(elapsed / maxf(0.01, delay), 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, Color(1.0, 0.22, 0.08, 0.08 + 0.12 * progress))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color("#ff754f"), 3.0 + 2.0 * progress, true)
