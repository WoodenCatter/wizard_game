class_name CooldownActionButton
extends Button

const BUTTON_SHEET := preload("res://assets/ui/action_buttons_dark_sheet.png")
const UI_FONT := preload("res://assets/fonts/MaShanZheng/MaShanZheng-Regular.ttf")

var _frame_texture: AtlasTexture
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
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", UI_FONT)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color("#fff1cf"))
	_label.add_theme_color_override("font_outline_color", Color(0.025, 0.035, 0.07, 0.96))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	queue_redraw()


func configure_skin(frame_index: int, accent_color: Color) -> void:
	_accent_color = accent_color
	_frame_texture = AtlasTexture.new()
	_frame_texture.atlas = BUTTON_SHEET
	# 图像生成的三枚按钮各占一个724像素方格。略裁掉方格透明边，
	# 再缩放到平板按钮尺寸，能够保留外框而不让按钮显得太小。
	_frame_texture.region = Rect2(float(clampi(frame_index, 0, 2) * 724 + 8), 24.0, 708.0, 684.0)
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
	if _frame_texture != null:
		draw_texture_rect(_frame_texture, Rect2(Vector2.ZERO, size), false)
	var inner := Rect2(size.x * 0.115, size.y * 0.22, size.x * 0.77, size.y * 0.56)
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
		draw_rect(fill_rect, Color(_accent_color, active_pulse if _active else 0.26), true)
	if _ready_ratio > 0.0 and _ready_ratio < 1.0:
		var water_y := inner.end.y - ready_height
		draw_line(Vector2(inner.position.x, water_y), Vector2(inner.end.x, water_y), Color(_accent_color, 0.82), 2.0)
