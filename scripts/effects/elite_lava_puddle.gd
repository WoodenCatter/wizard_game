class_name EliteLavaPuddle
extends Node2D

const EFFECT_TEXTURE := preload("res://assets/effects/enemy/elite_lava_puddle_sheet.png")
const COLLISION_HIT_TEST := preload("res://scripts/utils/collision_shape_hit_test.gd")
const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const REQUIRED_VISUAL_ANIMATIONS: Array[StringName] = [&"bubble"]
const ARMING_DELAY := 0.30
const VISUAL_POOL_CENTER_Y := 352.5

var radius := 60.0
var duration := 6.0
var damage_per_tick := 0.75
var tick_interval := 0.5
var target: GrayboxPlayer
var _elapsed := 0.0
var _tick_timer := 0.0
var _authored_visual_valid := false
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1
	add_to_group("combat_effects")
	add_to_group("elite_lava_puddles")
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(_sprite, REQUIRED_VISUAL_ANIMATIONS, "精英岩浆地面")
	if _authored_visual_valid:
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
	if _elapsed >= ARMING_DELAY and is_instance_valid(target) and COLLISION_HIT_TEST.overlaps_node_circle(target, global_position, radius):
		if _tick_timer <= 0.0:
			target.take_damage(damage_per_tick)
			_tick_timer = tick_interval
	var remaining := duration - _elapsed
	if remaining <= 1.0:
		modulate.a = clampf(remaining, 0.0, 1.0)
	if remaining <= 0.0:
		queue_free()
	queue_redraw()


func _apply_visual_scale() -> void:
	if not is_instance_valid(_sprite):
		return
	var cell_width := EFFECT_TEXTURE.get_width() / 6.0
	var visible_diameter := cell_width * 0.92
	var visual_scale := radius * 2.0 / maxf(1.0, visible_diameter)
	_sprite.scale = Vector2.ONE * visual_scale
	# 图集中圆形岩浆池略高于整张帧的几何中心；补偿后，外圈圆心与伤害圆心一致。
	var frame_center_y := EFFECT_TEXTURE.get_height() * 0.5
	_sprite.position = Vector2(0.0, (frame_center_y - VISUAL_POOL_CENTER_Y) * visual_scale)


func _draw() -> void:
	if _authored_visual_valid:
		return
	var pulse := 0.82 + 0.08 * sin(_elapsed * 7.0)
	draw_circle(Vector2.ZERO, radius * pulse, Color(0.72, 0.12, 0.03, 0.42))
	draw_arc(Vector2.ZERO, radius * pulse, 0.0, TAU, 48, Color("#ff7a32"), 4.0, true)
	for bubble_index in range(5):
		var phase := _elapsed * (1.8 + bubble_index * 0.13) + bubble_index * 1.2
		draw_circle(Vector2.from_angle(phase) * radius * 0.52, 4.0, Color("#ffc04d"))
