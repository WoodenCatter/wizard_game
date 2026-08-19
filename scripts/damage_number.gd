class_name GrayboxDamageNumber
extends Node2D

const LIFETIME := 0.85

var _elapsed := 0.0
var _text := ""
var _is_critical := false
var _drift := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func configure(amount: float, is_critical: bool) -> void:
	_is_critical = is_critical
	var amount_text := "%.0f" % amount if is_equal_approx(amount, roundf(amount)) else "%.1f" % amount
	_text = "暴击 %s" % amount_text if _is_critical else amount_text
	_drift = Vector2(randf_range(-14.0, 14.0), -72.0 if _is_critical else -58.0)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	position += _drift * delta
	var progress := clampf(_elapsed / LIFETIME, 0.0, 1.0)
	modulate = Color(1.0, 1.0, 1.0, 1.0 - progress)
	var scale_value := lerpf(1.18, 1.0, minf(progress * 3.0, 1.0)) if _is_critical else 1.0
	scale = Vector2.ONE * scale_value
	if _elapsed >= LIFETIME:
		queue_free()


func _draw() -> void:
	if _text.is_empty():
		return
	var font_size := 36 if _is_critical else 24
	var color := Color("#ff3048") if _is_critical else Color("#ef5362")
	var width := 180.0 if _is_critical else 110.0
	var start_x := -width * 0.5
	draw_string_outline(
		ThemeDB.fallback_font,
		Vector2(start_x, 0.0),
		_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		width,
		font_size,
		5,
		Color(0.12, 0.02, 0.03, 0.92)
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(start_x, 0.0),
		_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		width,
		font_size,
		color
	)
