class_name EliteLavaPuddle
extends Node2D

const EFFECT_TEXTURE := preload("res://assets/effects/enemy/elite_lava_puddle_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")
const ARMING_DELAY := 0.30

var radius := 60.0
var duration := 6.0
var damage_per_tick := 0.75
var tick_interval := 0.70
var target: GrayboxPlayer
var _elapsed := 0.0
var _tick_timer := 0.0
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1
	add_to_group("combat_effects")
	add_to_group("elite_lava_puddles")
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(EFFECT_TEXTURE, [
		{"name": &"bubble", "speed": 7.0, "loop": true},
	], 6)
	_sprite.position = Vector2(0.0, 18.0)
	_sprite.play(&"bubble")
	_apply_visual_scale()


func configure(
		world_position: Vector2,
		puddle_radius: float,
		lifetime: float,
		tick_damage: float,
		target_player: GrayboxPlayer
) -> void:
	global_position = world_position
	radius = puddle_radius
	duration = lifetime
	damage_per_tick = tick_damage
	target = target_player
	_apply_visual_scale()


func _process(delta: float) -> void:
	_elapsed += delta
	_tick_timer = maxf(0.0, _tick_timer - delta)
	if _elapsed >= ARMING_DELAY and is_instance_valid(target) and target.global_position.distance_to(global_position) <= radius:
		if _tick_timer <= 0.0:
			target.take_damage(damage_per_tick)
			_tick_timer = tick_interval
	var remaining := duration - _elapsed
	if remaining <= 1.0:
		modulate.a = clampf(remaining, 0.0, 1.0)
	if remaining <= 0.0:
		queue_free()


func _apply_visual_scale() -> void:
	if not is_instance_valid(_sprite):
		return
	var cell_width := EFFECT_TEXTURE.get_width() / 6.0
	var visible_diameter := cell_width * 0.92
	var visual_scale := radius * 2.0 / maxf(1.0, visible_diameter)
	_sprite.scale = Vector2.ONE * visual_scale
