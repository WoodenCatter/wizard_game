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
var _landed := false

@onready var _sprite: Sprite2D = $Bottle


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 5
	add_to_group("combat_effects")
	add_to_group("poison_bottle_projectiles")
	# The scene must never expose its authoring-time Sprite2D before configure().
	# A partially-created projectile used to leave a lone upright bottle at the
	# world origin when its spawning sequence was interrupted.
	_set_bottle_visible(_configured)
	call_deferred("_discard_if_unconfigured")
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
	_elapsed = 0.0
	_landed = false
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
	if is_instance_valid(_sprite):
		_sprite.position = Vector2.ZERO
		_sprite.rotation = 0.0
	_set_bottle_visible(true)
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if not _configured or _landed or is_queued_for_deletion():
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
	if _landed or is_queued_for_deletion():
		return
	_landed = true
	_configured = false
	set_process(false)
	_set_bottle_visible(false)
	var pool := POISON_POOL_SCENE.instantiate() as PoisonPool
	var world_parent := get_parent()
	if not is_instance_valid(world_parent):
		queue_free()
		return
	world_parent.add_child(pool)
	pool.configure(
		landing_position,
		pool_radius,
		pool_duration,
		damage_per_tick,
		tick_interval,
		target
	)
	queue_free()


func _discard_if_unconfigured() -> void:
	if not _configured and not _landed and not is_queued_for_deletion():
		queue_free()


func _set_bottle_visible(value: bool) -> void:
	if is_instance_valid(_sprite):
		_sprite.visible = value


func _draw() -> void:
	if not _configured:
		return
	var landing_local := to_local(landing_position)
	var warning_alpha := 0.10 + 0.16 * clampf(_elapsed / flight_duration, 0.0, 1.0)
	draw_circle(landing_local, pool_radius, Color(0.35, 0.92, 0.14, warning_alpha))
	draw_arc(landing_local, pool_radius, 0.0, TAU, 48, Color(0.58, 1.0, 0.25, 0.62), 2.5, true)
	draw_ellipse(Vector2.ZERO, 8.0, 3.5, Color(0.0, 0.0, 0.0, 0.28))
