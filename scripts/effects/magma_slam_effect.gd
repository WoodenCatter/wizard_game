class_name MagmaSlamEffect
extends Node2D

const EFFECT_TEXTURE := preload("res://assets/effects/enemy/enemy_attack_effects_sheet.png")
const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const REQUIRED_VISUAL_ANIMATIONS: Array[StringName] = [&"slam"]

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
var _authored_visual_valid := false
var _fallback_elapsed := 0.0
var _fallback_duration := 0.40


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	add_to_group("combat_effects")
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(_sprite, REQUIRED_VISUAL_ANIMATIONS, "岩浆跳砸特效")
	if is_instance_valid(_sprite):
		_sprite.position.y = -18.0
	if _authored_visual_valid:
		_sprite.animation_finished.connect(_on_animation_finished)
		_sprite.play(&"slam")
	else:
		queue_redraw()


func configure(radius: float) -> void:
	# 特效原图的圆环直径约占单格80%，据此把冲击外沿对齐伤害半径。
	var cell_width := EFFECT_TEXTURE.get_width() / 4.0
	var visible_diameter := cell_width * 0.80
	var visual_scale := radius * 2.0 / maxf(1.0, visible_diameter)
	scale = Vector2.ONE * visual_scale


func _on_animation_finished() -> void:
	queue_free()


func _process(delta: float) -> void:
	if _authored_visual_valid:
		return
	_fallback_elapsed += delta
	queue_redraw()
	if _fallback_elapsed >= _fallback_duration:
		queue_free()


func _draw() -> void:
	if _authored_visual_valid:
		return
	var progress := clampf(_fallback_elapsed / _fallback_duration, 0.0, 1.0)
	var local_radius := 108.0 * progress / maxf(0.01, scale.x)
	draw_circle(Vector2.ZERO, local_radius, Color(1.0, 0.28, 0.04, 0.18 * (1.0 - progress)))
	draw_arc(Vector2.ZERO, local_radius, 0.0, TAU, 48, Color(1.0, 0.72, 0.18, 1.0 - progress), 5.0, true)
