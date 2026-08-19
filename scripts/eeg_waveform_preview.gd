class_name GrayboxEegWaveformPreview
extends Control

var _left: PackedFloat32Array = PackedFloat32Array()
var _right: PackedFloat32Array = PackedFloat32Array()
var _range_uv := 200.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_diagnostics(value: Dictionary) -> void:
	_left = _to_float_array(value.get("waveform_left", []))
	_right = _to_float_array(value.get("waveform_right", []))
	_range_uv = maxf(1.0, float(value.get("waveform_range_uv", 200.0)))
	queue_redraw()


func _draw() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_rect(bounds, Color("#10182b"), true)
	draw_rect(bounds, Color("#425272"), false, 2.0)
	for index in range(1, 5):
		var x := size.x * float(index) / 5.0
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), Color(0.32, 0.40, 0.55, 0.34), 1.0)
	for index in range(1, 4):
		var y := size.y * float(index) / 4.0
		draw_line(Vector2(0.0, y), Vector2(size.x, y), Color(0.32, 0.40, 0.55, 0.34), 1.0)
	draw_line(Vector2(0.0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(0.65, 0.72, 0.86, 0.55), 1.0)
	_draw_channel(_left, Color("#3ee8f0"))
	_draw_channel(_right, Color("#ef80dc"))


func _draw_channel(samples: PackedFloat32Array, color_value: Color) -> void:
	if samples.size() < 2:
		return
	var points := PackedVector2Array()
	points.resize(samples.size())
	for index in range(samples.size()):
		var x := size.x * float(index) / float(samples.size() - 1)
		var normalized := clampf(samples[index] / _range_uv, -1.0, 1.0)
		points[index] = Vector2(x, size.y * (0.5 - normalized * 0.45))
	draw_polyline(points, color_value, 1.5, true)


func _to_float_array(value: Variant) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if value is Array:
		for item in value:
			result.append(float(item))
	elif value is PackedFloat32Array:
		result = value
	return result
