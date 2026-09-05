class_name PoisonPool
extends Node2D

const COLLISION_HIT_TEST := preload("res://scripts/utils/collision_shape_hit_test.gd")
const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const REQUIRED_ANIMATIONS: Array[StringName] = [&"active"]
const POISON_DAMAGE_CHANNEL := &"poison_pool"
const ARMING_DELAY := 0.12

var radius := 62.0
var duration := 6.0
var damage_per_tick := 0.6
var tick_interval := 0.5
var target: GrayboxPlayer
var _elapsed := 0.0
var _authored_visual_valid := false

@onready var _sprite: AnimatedSprite2D = $VisualRoot/AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1
	add_to_group("combat_effects")
	add_to_group("poison_pools")
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(_sprite, REQUIRED_ANIMATIONS, "毒师毒圈")
	if _authored_visual_valid:
		_sprite.play(&"active")
	queue_redraw()


func configure(
		world_position: Vector2,
		hazard_radius: float,
		lifetime: float,
		tick_damage: float,
		damage_interval: float,
		target_player: GrayboxPlayer
) -> void:
	global_position = world_position
	radius = hazard_radius
	duration = lifetime
	damage_per_tick = tick_damage
	tick_interval = maxf(0.05, damage_interval)
	target = target_player
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if (
		_elapsed >= ARMING_DELAY
		and is_instance_valid(target)
		and COLLISION_HIT_TEST.overlaps_node_circle(target, global_position, radius)
	):
		target.try_take_periodic_damage(POISON_DAMAGE_CHANNEL, damage_per_tick, tick_interval)
	var remaining := duration - _elapsed
	if remaining <= 1.0:
		modulate.a = clampf(remaining, 0.0, 1.0)
	if remaining <= 0.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _authored_visual_valid:
		return
	var pulse := 0.94 + 0.03 * sin(_elapsed * 6.5)
	draw_circle(Vector2.ZERO, radius * pulse, Color(0.27, 0.72, 0.08, 0.36))
	draw_arc(Vector2.ZERO, radius * pulse, 0.0, TAU, 48, Color("#8fe53e"), 3.0, true)
	var skull_center := Vector2(0.0, -16.0 - sin(_elapsed * 3.5) * 4.0)
	draw_circle(skull_center, 10.0, Color(0.72, 1.0, 0.56, 0.78))
	draw_circle(skull_center + Vector2(-4.0, -1.0), 2.2, Color("#214225"))
	draw_circle(skull_center + Vector2(4.0, -1.0), 2.2, Color("#214225"))
	draw_rect(Rect2(skull_center + Vector2(-5.0, 7.0), Vector2(10.0, 5.0)), Color(0.72, 1.0, 0.56, 0.78))
