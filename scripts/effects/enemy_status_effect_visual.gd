class_name EnemyStatusEffectVisual
extends Node2D

const EFFECT_TEXTURE := preload("res://assets/effects/weapons/enemy_status_effects_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")

var _burn_sprite: AnimatedSprite2D
var _frost_sprite: AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -1
	var frames := SHEET_BUILDER.build_from_rows(EFFECT_TEXTURE, [
		{"name": &"burn", "speed": 9.0, "loop": true},
		{"name": &"frost", "speed": 8.0, "loop": true},
	], 6)
	_burn_sprite = AnimatedSprite2D.new()
	_burn_sprite.name = "Burn"
	_burn_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_burn_sprite.sprite_frames = frames
	_burn_sprite.scale = Vector2.ONE * 0.115
	_burn_sprite.play(&"burn")
	add_child(_burn_sprite)
	_frost_sprite = AnimatedSprite2D.new()
	_frost_sprite.name = "Frost"
	_frost_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_frost_sprite.sprite_frames = frames
	_frost_sprite.scale = Vector2.ONE * 0.105
	_frost_sprite.play(&"frost")
	add_child(_frost_sprite)
	set_states(false, false)


func set_states(burn_active: bool, frost_active: bool) -> void:
	if not is_instance_valid(_burn_sprite) or not is_instance_valid(_frost_sprite):
		return
	_burn_sprite.visible = burn_active
	_frost_sprite.visible = frost_active
	_burn_sprite.position = Vector2(-14.0 if frost_active else 0.0, 17.0)
	_frost_sprite.position = Vector2(14.0 if burn_active else 0.0, 18.0)
