class_name CooldownActionButton
extends Button

const UI_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")

var _accent_color := Color("#73ddff")
var _ready_ratio := 1.0
var _active := false
var _label: Label


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	var empty_style := StyleBoxEmpty.new()
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		add_theme_stylebox_override(state, empty_style)
	text = ""
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_constant_override("line_spacing", 5)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", UI_FONT)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color("#f6f0df"))
	_label.add_theme_color_override("font_outline_color", Color(0.025, 0.035, 0.07, 0.96))
	_label.add_theme_constant_override("outline_size", 2)
	add_child(_label)
	queue_redraw()


func configure_skin(_frame_index: int, accent_color: Color) -> void:
	_accent_color = accent_color
	queue_redraw()


func set_display_text(value: String) -> void:
	if is_instance_valid(_label):
		_label.text = value
	else:
		set_meta("pending_text", value)


func set_visual_state(cooldown_remaining: float, cooldown_total: float, active: bool) -> void:
	_active = active
	_ready_ratio = 1.0 if cooldown_total <= 0.0 else clampf(1.0 - cooldown_remaining / cooldown_total, 0.0, 1.0)
	queue_redraw()


func _process(_delta: float) -> void:
	if is_instance_valid(_label) and has_meta("pending_text"):
		_label.text = String(get_meta("pending_text"))
		remove_meta("pending_text")
	if _active:
		queue_redraw()


func _draw() -> void:
	# 与设置页一致的干净深色框。三个动作仅靠边框色区分，避免花纹压住文字。
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#111725") if not button_pressed else Color("#1a2436")
	if is_hovered():
		frame.bg_color = frame.bg_color.lightened(0.06)
	frame.border_color = Color(_accent_color, 0.90)
	frame.set_border_width_all(3)
	frame.corner_radius_top_left = 10
	frame.corner_radius_top_right = 10
	frame.corner_radius_bottom_left = 10
	frame.corner_radius_bottom_right = 10
	draw_style_box(frame, Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)))
	var inner := Rect2(6.0, 6.0, maxf(0.0, size.x - 12.0), maxf(0.0, size.y - 12.0))
	var ready_height := inner.size.y * _ready_ratio
	var dark_height := inner.size.y - ready_height
	if dark_height > 0.5:
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, dark_height)), Color(0.015, 0.02, 0.045, 0.78), true)
	if ready_height > 0.5:
		var fill_rect := Rect2(
			Vector2(inner.position.x, inner.end.y - ready_height),
			Vector2(inner.size.x, ready_height)
		)
		var active_pulse := 0.40 + sin(Time.get_ticks_msec() * 0.008) * 0.08
		draw_rect(fill_rect, Color(_accent_color, active_pulse if _active else 0.20), true)
	if _ready_ratio > 0.0 and _ready_ratio < 1.0:
		var water_y := inner.end.y - ready_height
		draw_line(Vector2(inner.position.x, water_y), Vector2(inner.end.x, water_y), Color(_accent_color, 0.82), 2.0)
