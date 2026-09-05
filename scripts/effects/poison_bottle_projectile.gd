class_name PoisonBottleProjectile
extends Node2D

const POISON_POOL_SCENE := preload("res://scenes/effects/poison_pool.tscn")
const ARC_HEIGHT := 92.0

var start_position := Vector2.ZERO
var landing_position := Vector2.ZERO
var flight_duration := 1.0
var pool_radius := 62.0
var pool_duration := 6.0
var damage_per_tick := 0.6
var tick_interval := 0.5
var target: GrayboxPlayer
var _elapsed := 0.0
var _configured := false

@onready var _sprite: Sprite2D = $Bottle


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 5
	add_to_group("combat_effects")
	queue_redraw()


func configure(
		world_start: Vector2,
		world_landing: Vector2,
		duration: float,
		hazard_radius: float,
		hazard_duration: float,
		tick_damage: float,
		damage_interval: float,
		target_player: GrayboxPlayer
) -> void:
	start_position = world_start
	landing_position = world_landing
	flight_duration = maxf(0.1, duration)
	pool_radius = hazard_radius
	pool_duration = hazard_duration
	damage_per_tick = tick_damage
	tick_interval = maxf(0.05, damage_interval)
	target = target_player
	global_position = start_position
	_configured = true
	queue_redraw()


func _process(delta: float) -> void:
	if not _configured:
		return
	_elapsed = minf(flight_duration, _elapsed + delta)
	var progress := clampf(_elapsed / flight_duration, 0.0, 1.0)
	global_position = start_position.lerp(landing_position, progress)
	if is_instance_valid(_sprite):
		_sprite.position.y = -sin(progress * PI) * ARC_HEIGHT
		_sprite.rotation += delta * 7.5
	queue_redraw()
	if progress >= 1.0:
		_land()


func _land() -> void:
	_configured = false
	var pool := POISON_POOL_SCENE.instantiate() as PoisonPool
	get_parent().add_child(pool)
	pool.configure(
		landing_position,
		pool_radius,
		pool_duration,
		damage_per_tick,
		tick_interval,
		target
	)
	queue_free()


func _draw() -> void:
	if not _configured:
		return
	var landing_local := to_local(landing_position)
	var warning_alpha := 0.10 + 0.16 * clampf(_elapsed / flight_duration, 0.0, 1.0)
	draw_circle(landing_local, pool_radius, Color(0.35, 0.92, 0.14, warning_alpha))
	draw_arc(landing_local, pool_radius, 0.0, TAU, 48, Color(0.58, 1.0, 0.25, 0.62), 2.5, true)
	draw_ellipse(Vector2.ZERO, 8.0, 3.5, Color(0.0, 0.0, 0.0, 0.28))
