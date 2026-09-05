class_name HealthPotion
extends Node2D

const POTION_TEXTURE := preload("res://assets/props/health_potion.png")
const POTION_SCALE := 0.065
const UI_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")

var target: GrayboxPlayer
var heal_amount := 5.0
var interaction_distance := 92.0
var _elapsed := 0.0
var _sprite: Sprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	add_to_group("health_potions")
	_sprite = get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	if is_instance_valid(_sprite):
		_sprite.texture = POTION_TEXTURE
		_sprite.scale = Vector2.ONE * POTION_SCALE
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func configure(player: GrayboxPlayer, amount: float = 5.0) -> void:
	target = player
	heal_amount = maxf(0.0, amount)


func is_near_player() -> bool:
	return is_instance_valid(target) and target.global_position.distance_to(global_position) <= interaction_distance


func drink() -> float:
	if not is_instance_valid(target):
		return 0.0
	var restored := target.heal(heal_amount)
	if restored > 0.0:
		queue_free()
	return restored


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_sprite):
		_sprite.position.y = sin(_elapsed * 2.6) * 3.0
	queue_redraw()


func _draw() -> void:
	var bob := sin(_elapsed * 2.6) * 3.0
	draw_ellipse(Vector2(0.0, 24.0), 24.0, 8.0, Color(0.0, 0.0, 0.0, 0.28))
	if not is_instance_valid(_sprite) or _sprite.texture == null:
		draw_circle(Vector2(0.0, bob), 31.0, Color(1.0, 0.18, 0.25, 0.10))
		draw_rect(Rect2(-10.0, -25.0 + bob, 20.0, 9.0), Color("#d8c6a2"))
		draw_rect(Rect2(-14.0, -17.0 + bob, 28.0, 39.0), Color("#f5e7d3"), true)
		draw_rect(Rect2(-11.0, -12.0 + bob, 22.0, 31.0), Color("#d9364b"), true)
		draw_line(Vector2(-7.0, -8.0 + bob), Vector2(-7.0, 14.0 + bob), Color(1.0, 0.72, 0.75, 0.75), 4.0, true)
	draw_string(UI_FONT, Vector2(-52.0, -45.0 + bob), "+5 生命", HORIZONTAL_ALIGNMENT_CENTER, 104.0, 18, Color("#ffabb4"))
