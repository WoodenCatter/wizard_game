class_name ParchmentUIStyle
extends RefCounted

const MENU_PANEL_TEXTURE := preload("res://assets/ui/parchment_menu_panel_dark.png")
const MENU_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")

const TEXT_COLOR := Color("#f1dfb9")
const TITLE_COLOR := Color("#ffd577")
const ACCENT_COLOR := Color("#8edcff")
const MUTED_COLOR := Color("#c2ad84")
const SUCCESS_COLOR := Color("#9beaab")
const ERROR_COLOR := Color("#ff9a8d")
const COST_COLOR := Color("#ffd074")
const DISABLED_COLOR := Color("#9d9381")


static func add_menu_background(parent: Control) -> TextureRect:
	var shade := ColorRect.new()
	shade.name = "MenuShade"
	shade.color = Color(0.005, 0.008, 0.02, 0.91)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)

	var parchment := TextureRect.new()
	parchment.name = "ParchmentBackground"
	parchment.texture = MENU_PANEL_TEXTURE
	parchment.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	parchment.stretch_mode = TextureRect.STRETCH_SCALE
	parchment.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parchment.set_anchors_preset(Control.PRESET_CENTER)
	set_offsets(parchment, -600.0, -340.0, 600.0, 340.0)
	parchment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(parchment)
	return parchment


static func style_label(label: Label, role: StringName = &"body") -> void:
	label.add_theme_font_override("font", MENU_FONT)
	var color := TEXT_COLOR
	match role:
		&"title": color = TITLE_COLOR
		&"accent": color = ACCENT_COLOR
		&"muted": color = MUTED_COLOR
		&"success": color = SUCCESS_COLOR
		&"error": color = ERROR_COLOR
		&"cost": color = COST_COLOR
		&"disabled": color = DISABLED_COLOR
	label.add_theme_color_override("font_color", color)
	if role == &"title":
		label.add_theme_constant_override("outline_size", 3)
		label.add_theme_color_override("font_outline_color", Color("#3b210d"))
	else:
		label.add_theme_constant_override("outline_size", 2)
		label.add_theme_color_override("font_outline_color", Color(0.08, 0.045, 0.018, 0.8))


static func style_button(button: Button, selected: bool = false) -> void:
	button.add_theme_font_override("font", MENU_FONT)
	button.add_theme_color_override("font_color", Color("#fff0c8"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("#fff4c9"))
	button.add_theme_color_override("font_disabled_color", Color("#b9aa8c"))
	button.add_theme_constant_override("outline_size", 1)
	button.add_theme_color_override("font_outline_color", Color("#24150e"))
	var normal_color := Color("#294762") if selected else Color("#563521")
	var normal_border := Color("#f0bd50") if selected else Color("#c98a32")
	button.add_theme_stylebox_override("normal", _button_box(normal_color, normal_border))
	button.add_theme_stylebox_override("hover", _button_box(Color("#6d4729"), Color("#f0bd50")))
	button.add_theme_stylebox_override("pressed", _button_box(Color("#253b54"), Color("#7cd8e8"), 1.0))
	button.add_theme_stylebox_override("disabled", _button_box(Color("#534a40"), Color("#8e7758"), 0.55))


static func style_content_panel(panel: Panel) -> void:
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.03, 0.045, 0.075, 0.34)
	panel_style.border_color = Color("#a97832")
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(10)
	panel_style.shadow_color = Color(0.17, 0.09, 0.04, 0.22)
	panel_style.shadow_size = 5
	panel_style.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", panel_style)


static func set_offsets(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


static func _button_box(background: Color, border: Color, opacity: float = 1.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	background.a *= opacity
	border.a *= opacity
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	style.shadow_color = Color(0.08, 0.035, 0.015, 0.45 * opacity)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0.0, 3.0)
	return style
