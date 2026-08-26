class_name PrismBeamEffect
extends Node2D

var lifetime := 0.28
var remaining := 0.28
var beam_half_width := 24.0
var rarity_tint := Color("#b778ff")
var _segments: Array[PackedVector2Array] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 5
	queue_redraw()


func configure(segments: Array[PackedVector2Array], width: float, tint: Color) -> void:
	_segments.clear()
	if segments.is_empty():
		queue_free()
		return
	global_position = segments[0][0]
	for segment in segments:
		if segment.size() < 2:
			continue
		_segments.append(PackedVector2Array([
			to_local(segment[0]),
			to_local(segment[1]),
		]))
	beam_half_width = maxf(3.0, width)
	rarity_tint = tint
	remaining = lifetime
	queue_redraw()


func _process(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _segments.is_empty():
		return
	var fade_start := lifetime * 0.42
	var alpha := clampf(remaining / fade_start, 0.0, 1.0)
	var glow_width := beam_half_width * 2.7
	var body_width := beam_half_width * 1.35
	var core_width := maxf(2.0, beam_half_width * 0.42)
	var glow_color := Color(0.43, 0.20, 1.0, 0.18 * alpha)
	var edge_color := Color(rarity_tint.r, rarity_tint.g, rarity_tint.b, 0.58 * alpha)
	var beam_color := Color(0.34, 0.85, 1.0, 0.92 * alpha)
	var core_color := Color(0.93, 0.99, 1.0, alpha)
	for segment in _segments:
		var start := segment[0]
		var finish := segment[1]
		draw_line(start, finish, glow_color, glow_width, true)
		draw_line(start, finish, edge_color, body_width * 1.18, true)
		draw_line(start, finish, beam_color, body_width, true)
		draw_line(start, finish, core_color, core_width, true)
	_draw_beam_knot(_segments[0][0], alpha, true)
	for segment in _segments:
		_draw_beam_knot(segment[1], alpha, false)


func _draw_beam_knot(point: Vector2, alpha: float, is_origin: bool) -> void:
	var radius := beam_half_width * (0.72 if is_origin else 0.58)
	draw_circle(point, radius * 1.9, Color(0.35, 0.22, 1.0, 0.14 * alpha))
	draw_circle(point, radius, Color(0.36, 0.88, 1.0, 0.86 * alpha))
	draw_circle(point, radius * 0.42, Color(0.96, 1.0, 1.0, alpha))
