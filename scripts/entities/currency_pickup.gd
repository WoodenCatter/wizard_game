class_name GrayboxCurrencyPickup
extends Node2D

signal collected(pickup: GrayboxCurrencyPickup)

const CURRENCY_TEXTURE := preload("res://assets/props/currency_pickups_sheet.png")
const CURRENCY_ORDER := {"silver": 0, "gold": 1, "diamond": 2}
const PICKUP_SCALE := 0.055

var currency := "silver"
var amount := 1
var attraction_delay := 1.0
var attraction_speed := 640.0
var target: Node2D
var previous_position := Vector2.ZERO
var _collected := false
var _sprite: Sprite2D
var _animation_player: AnimationPlayer
var _elapsed := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sprite = get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	_animation_player = get_node_or_null("VisualRoot/AnimationPlayer") as AnimationPlayer
	_apply_currency_texture()
	previous_position = global_position
	queue_redraw()


func configure(currency_id: StringName, amount_value: int, target_node: Node2D, delay: float = 1.0) -> void:
	currency = String(currency_id)
	amount = maxi(1, amount_value)
	target = target_node
	attraction_delay = maxf(0.0, delay)
	_apply_currency_texture()
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_sprite):
		_sprite.position.y = sin(_elapsed * 3.1) * 2.0
	if _collected or not is_instance_valid(target):
		return
	attraction_delay = maxf(0.0, attraction_delay - delta)
	if attraction_delay > 0.0:
		return
	previous_position = global_position
	global_position = global_position.move_toward(target.global_position, attraction_speed * delta)
	queue_redraw()
	if global_position.distance_to(target.global_position) < 22.0:
		_collected = true
		collected.emit(self)
		queue_free()


func _apply_currency_texture() -> void:
	if not is_instance_valid(_sprite):
		return
	var atlas := AtlasTexture.new()
	atlas.atlas = CURRENCY_TEXTURE
	var cell_size := CURRENCY_TEXTURE.get_size() / Vector2(3.0, 1.0)
	var currency_index := int(CURRENCY_ORDER.get(currency, 0))
	atlas.region = Rect2(Vector2(cell_size.x * float(currency_index), 0.0), cell_size)
	_sprite.texture = atlas
	_sprite.scale = Vector2.ONE * PICKUP_SCALE
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	if attraction_delay <= 0.0 and previous_position.distance_to(global_position) > 1.0:
		draw_line(to_local(previous_position), Vector2.ZERO, Color(0.75, 0.9, 1.0, 0.28), 3.0, true)
	if is_instance_valid(_sprite) and _sprite.texture != null:
		return
	match currency:
		"gold":
			draw_circle(Vector2.ZERO, 10.0, Color("#f4c542"))
			draw_circle(Vector2.ZERO, 10.0, Color("#fff0a1"), false, 2.0, true)
		"diamond":
			var points := PackedVector2Array([Vector2(0.0, -12.0), Vector2(10.0, 0.0), Vector2(0.0, 12.0), Vector2(-10.0, 0.0)])
			draw_colored_polygon(points, Color("#56ddf2"))
			draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Color("#c8f9ff"), 2.0, true)
		_:
			draw_circle(Vector2.ZERO, 9.0, Color("#c9d3dd"))
			draw_circle(Vector2.ZERO, 9.0, Color.WHITE, false, 2.0, true)
