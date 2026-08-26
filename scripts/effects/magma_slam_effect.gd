class_name MagmaSlamEffect
extends Node2D

const EFFECT_TEXTURE := preload("res://assets/effects/enemy/enemy_attack_effects_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	add_to_group("combat_effects")
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(EFFECT_TEXTURE, [
		{"name": &"orb", "speed": 10.0, "loop": true},
		{"name": &"arrow", "speed": 10.0, "loop": true},
		# 第三帧的火焰向上越过了规则行边界，向上扩展取样区域以保留完整圆环。
		{"name": &"slam", "speed": 10.0, "loop": false, "region_y": 620.0, "region_height": 466.0},
	])
	_sprite.position.y = -18.0
	_sprite.animation_finished.connect(_on_animation_finished)
	_sprite.play(&"slam")


func configure(radius: float) -> void:
	# 特效原图的圆环直径约占单格80%，据此把冲击外沿对齐伤害半径。
	var cell_width := EFFECT_TEXTURE.get_width() / 4.0
	var visible_diameter := cell_width * 0.80
	var visual_scale := radius * 2.0 / maxf(1.0, visible_diameter)
	scale = Vector2.ONE * visual_scale


func _on_animation_finished() -> void:
	queue_free()
