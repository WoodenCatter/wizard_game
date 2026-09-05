class_name HubLandmark
extends Node2D

enum Kind { MONUMENT, GUIDE_SIGN }

const UI_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")
const MONUMENT_TEXTURE := preload("res://assets/environment/hub_monument.png")
const GUIDE_TEXTURE := preload("res://assets/environment/hub_adventure_guide.png")

var kind := Kind.MONUMENT
var _sprite: Sprite2D
var _caption: Label


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "PropSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_caption = Label.new()
	_caption.name = "Caption"
	_caption.position = Vector2(-90.0, 78.0)
	_caption.size = Vector2(180.0, 32.0)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_override("font", UI_FONT)
	_caption.add_theme_font_size_override("font_size", 19)
	_caption.add_theme_color_override("font_color", Color("#e7dfd1"))
	_caption.add_theme_color_override("font_outline_color", Color("#111827"))
	_caption.add_theme_constant_override("outline_size", 3)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)
	_apply_kind_visual()


func configure(new_kind: Kind) -> void:
	kind = new_kind
	if is_node_ready():
		_apply_kind_visual()
	queue_redraw()


func _apply_kind_visual() -> void:
	if not is_instance_valid(_sprite):
		return
	var texture := MONUMENT_TEXTURE if kind == Kind.MONUMENT else GUIDE_TEXTURE
	_sprite.texture = texture
	# 悬浮书初版在900像素初始房间中太抢眼，缩为原显示高度的一半。
	var target_height := 158.0 if kind == Kind.MONUMENT else 89.0
	var source_height := maxf(1.0, float(texture.get_height()))
	_sprite.scale = Vector2.ONE * target_height / source_height
	_sprite.position = Vector2(0.0, -2.0)
	_caption.text = "远征纪念碑" if kind == Kind.MONUMENT else "冒险指南"
	_caption.position.y = 78.0 if kind == Kind.MONUMENT else 48.0


func _draw() -> void:
	# 正式素材缺失时保留代码灰盒，导入异常也不会让交互物完全消失。
	if is_instance_valid(_sprite) and _sprite.texture != null:
		return
	if kind == Kind.MONUMENT:
		_draw_monument()
	else:
		_draw_guide_sign()


func _draw_monument() -> void:
	# 低矮石碑，避免遮住角色；蓝色符文与法阵配色相呼应。
	_draw_ellipse_shape(Vector2(0.0, 35.0), 48.0, 13.0, Color(0.0, 0.0, 0.0, 0.38))
	draw_rect(Rect2(-48.0, 21.0, 96.0, 20.0), Color("#3b4656"), true)
	draw_rect(Rect2(-39.0, 10.0, 78.0, 18.0), Color("#59677a"), true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-29.0, 12.0), Vector2(-25.0, -58.0), Vector2(0.0, -77.0),
		Vector2(25.0, -58.0), Vector2(29.0, 12.0),
	]), Color("#77869a"))
	draw_polyline(PackedVector2Array([
		Vector2(-29.0, 12.0), Vector2(-25.0, -58.0), Vector2(0.0, -77.0),
		Vector2(25.0, -58.0), Vector2(29.0, 12.0),
	]), Color("#a7b4c4"), 3.0, true)
	draw_circle(Vector2(0.0, -35.0), 10.0, Color(0.25, 0.78, 1.0, 0.24))
	draw_arc(Vector2(0.0, -35.0), 10.0, 0.0, TAU, 24, Color("#71d8ff"), 3.0, true)
	draw_string(UI_FONT, Vector2(-62.0, 70.0), "远征纪念碑", HORIZONTAL_ALIGNMENT_CENTER, 124.0, 20, Color("#d8e6f5"))


func _draw_guide_sign() -> void:
	_draw_ellipse_shape(Vector2(0.0, 34.0), 54.0, 12.0, Color(0.0, 0.0, 0.0, 0.34))
	draw_circle(Vector2(0.0, 12.0), 45.0, Color("#29375b"))
	draw_rect(Rect2(-47.0, -46.0, 44.0, 62.0), Color("#e7d5a8"), true)
	draw_rect(Rect2(3.0, -46.0, 44.0, 62.0), Color("#f0dfb7"), true)
	draw_line(Vector2(0.0, -44.0), Vector2(0.0, 17.0), Color("#8d6b45"), 3.0, true)


func _draw_ellipse_shape(center: Vector2, radius_x: float, radius_y: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(32):
		var angle := TAU * float(index) / 32.0
		points.append(center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
	draw_colored_polygon(points, color)
