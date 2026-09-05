class_name EnemyStatusEffectVisual
extends Node2D

const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const BURN_ANIMATIONS: Array[StringName] = [&"burn"]
const FROST_ANIMATIONS: Array[StringName] = [&"frost"]

var _burn_visual_valid := false
var _frost_visual_valid := false
var _burn_active := false
var _frost_active := false

@onready var _burn_sprite: AnimatedSprite2D = $VisualRoot/Burn
@onready var _frost_sprite: AnimatedSprite2D = $VisualRoot/Frost


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -1
	_burn_visual_valid = ANIMATION_VALIDATOR.require_animations(_burn_sprite, BURN_ANIMATIONS, "敌人灼烧效果")
	_frost_visual_valid = ANIMATION_VALIDATOR.require_animations(_frost_sprite, FROST_ANIMATIONS, "敌人寒冰效果")
	if is_instance_valid(_burn_sprite):
		_burn_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_burn_sprite.scale = Vector2.ONE * 0.115
	if is_instance_valid(_frost_sprite):
		_frost_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_frost_sprite.scale = Vector2.ONE * 0.105
	if _burn_visual_valid:
		_burn_sprite.play(&"burn")
	if _frost_visual_valid:
		_frost_sprite.play(&"frost")
	set_states(false, false)


func set_states(burn_active: bool, frost_active: bool) -> void:
	_burn_active = burn_active
	_frost_active = frost_active
	if is_instance_valid(_burn_sprite):
		_burn_sprite.visible = burn_active and _burn_visual_valid
		_burn_sprite.position = Vector2(-14.0 if frost_active else 0.0, 17.0)
	if is_instance_valid(_frost_sprite):
		_frost_sprite.visible = frost_active and _frost_visual_valid
		_frost_sprite.position = Vector2(14.0 if burn_active else 0.0, 18.0)
	queue_redraw()


func _draw() -> void:
	if _burn_active and not _burn_visual_valid:
		var burn_position := Vector2(-14.0 if _frost_active else 0.0, 17.0)
		draw_circle(burn_position, 9.0, Color(1.0, 0.25, 0.05, 0.72))
		draw_colored_polygon(PackedVector2Array([
			burn_position + Vector2(-7.0, 2.0),
			burn_position + Vector2(0.0, -15.0),
			burn_position + Vector2(7.0, 2.0),
		]), Color("#ff9a32"))
	if _frost_active and not _frost_visual_valid:
		var frost_position := Vector2(14.0 if _burn_active else 0.0, 18.0)
		draw_colored_polygon(PackedVector2Array([
			frost_position + Vector2(0.0, -15.0),
			frost_position + Vector2(9.0, 2.0),
			frost_position + Vector2(0.0, 9.0),
			frost_position + Vector2(-9.0, 2.0),
		]), Color("#74dfff"))
