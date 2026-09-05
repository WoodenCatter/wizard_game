class_name HangingRoomSign
extends Control

const UI_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")
const SIGN_TEXTURE := preload("res://assets/ui/room_hanging_sign.png")

var _label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(360.0, 76.0)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.offset_top = 18.0
	_label.offset_bottom = -8.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UI_FONT)
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_color", Color("#f7dfad"))
	_label.add_theme_color_override("font_outline_color", Color("#27140c"))
	_label.add_theme_constant_override("outline_size", 3)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	queue_redraw()


func set_text(value: String) -> void:
	if is_instance_valid(_label):
		_label.text = value
	else:
		set_meta("pending_text", value)


func _process(_delta: float) -> void:
	if is_instance_valid(_label) and has_meta("pending_text"):
		_label.text = String(get_meta("pending_text"))
		remove_meta("pending_text")


func _draw() -> void:
	if SIGN_TEXTURE != null:
		# 生成图上方为长链条；HUD只截取链条末端与木牌主体，避免木牌文字区过小。
		var cropped := AtlasTexture.new()
		cropped.atlas = SIGN_TEXTURE
		cropped.region = Rect2(
			0.0,
			float(SIGN_TEXTURE.get_height()) * 0.22,
			float(SIGN_TEXTURE.get_width()),
			float(SIGN_TEXTURE.get_height()) * 0.70
		)
		draw_texture_rect(cropped, Rect2(Vector2.ZERO, size), false)
		return
	# 素材缺失时使用代码木牌兜底。
	draw_line(Vector2(78.0, 0.0), Vector2(88.0, 20.0), Color("#806342"), 5.0, true)
	draw_line(Vector2(size.x - 78.0, 0.0), Vector2(size.x - 88.0, 20.0), Color("#806342"), 5.0, true)
	var shadow := Rect2(13.0, 20.0, size.x - 26.0, size.y - 20.0)
	draw_rect(Rect2(shadow.position + Vector2(0.0, 5.0), shadow.size), Color(0.0, 0.0, 0.0, 0.45), true)
	draw_rect(shadow, Color("#6c3f24"), true)
	draw_rect(shadow.grow(-5.0), Color("#9a6033"), true)
	draw_line(Vector2(22.0, 34.0), Vector2(size.x - 22.0, 34.0), Color("#c88a4e"), 3.0, true)
	draw_line(Vector2(22.0, size.y - 10.0), Vector2(size.x - 22.0, size.y - 10.0), Color("#4c291b"), 3.0, true)
	for nail_x in [28.0, size.x - 28.0]:
		draw_circle(Vector2(nail_x, 31.0), 4.0, Color("#d6ad61"))
