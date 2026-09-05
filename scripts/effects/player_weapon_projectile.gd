class_name PlayerWeaponProjectile
extends Node2D

const COLLISION_HIT_TEST := preload("res://scripts/utils/collision_shape_hit_test.gd")
const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const REQUIRED_VISUAL_ANIMATIONS: Array[StringName] = [&"fly", &"impact"]

var direction := Vector2.RIGHT
var speed := 520.0
var damage := 2.0
var is_critical := false
var radius := 8.0
var room_bounds := Rect2()
var room_environment: GrayboxRoomVisual
var _impacting := false
var _authored_visual_valid := false
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4
	add_to_group("combat_effects")
	add_to_group("player_projectiles")
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(_sprite, REQUIRED_VISUAL_ANIMATIONS, "星砂法杖飞行物")
	if is_instance_valid(_sprite):
		_sprite.scale = Vector2.ONE * 0.12
	if _authored_visual_valid:
		_sprite.play(&"fly")
	queue_redraw()


func configure(
		start_position: Vector2,
		travel_direction: Vector2,
		travel_speed: float,
		damage_value: float,
		critical: bool,
		bounds: Rect2,
		environment: GrayboxRoomVisual
) -> void:
	global_position = start_position
	direction = travel_direction.normalized()
	speed = travel_speed
	damage = damage_value
	is_critical = critical
	room_bounds = bounds
	room_environment = environment
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if _impacting:
		return
	var segment_start := global_position
	var movement := direction * speed * delta
	var segment_end := segment_start + movement
	var wall_hit := {}
	if is_instance_valid(room_environment):
		wall_hit = room_environment.raycast_environment(segment_start, direction, movement.length(), radius)
		if bool(wall_hit.get("hit", false)):
			segment_end = Vector2(wall_hit.position)

	var enemy_hit := _first_enemy_on_segment(segment_start, segment_end)
	var hit_enemy := enemy_hit.get("enemy") as GrayboxEnemy
	if is_instance_valid(hit_enemy):
		global_position = Vector2(enemy_hit.get("point", segment_end))
		hit_enemy.take_damage(damage, is_critical)
		_start_impact()
		return

	global_position = segment_end
	if bool(wall_hit.get("hit", false)) or not room_bounds.grow(-radius).has_point(global_position):
		_start_impact()
	else:
		queue_redraw()


func _first_enemy_on_segment(segment_start: Vector2, segment_end: Vector2) -> Dictionary:
	var nearest: GrayboxEnemy
	var nearest_point := segment_end
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("room_enemies"):
		var enemy := node as GrayboxEnemy
		if not is_instance_valid(enemy) or bool(enemy.get("_dying")):
			continue
		var hit := COLLISION_HIT_TEST.intersect_node_segment(enemy, segment_start, segment_end, radius)
		if not bool(hit.get("hit", false)):
			continue
		var along := float(hit.get("along", INF))
		if along < nearest_distance:
			nearest_distance = along
			nearest = enemy
			nearest_point = Vector2(hit.get("point", segment_end))
	return {"enemy": nearest, "point": nearest_point}


func _start_impact() -> void:
	if _impacting:
		return
	_impacting = true
	set_physics_process(false)
	rotation = 0.0
	if _authored_visual_valid:
		_sprite.scale = Vector2.ONE * 0.15
		_sprite.play(&"impact")
	else:
		queue_redraw()
	await get_tree().create_timer(0.44, false).timeout
	if is_instance_valid(self):
		queue_free()


func _draw() -> void:
	if _authored_visual_valid:
		return
	if _impacting:
		draw_circle(Vector2.ZERO, radius * 2.0, Color(0.45, 0.90, 1.0, 0.28))
		draw_arc(Vector2.ZERO, radius * 2.0, 0.0, TAU, 24, Color("#8deeff"), 3.0, true)
		return
	draw_line(Vector2(-18.0, 0.0), Vector2.ZERO, Color(0.45, 0.90, 1.0, 0.28), 5.0, true)
	draw_circle(Vector2.ZERO, radius, Color("#8deeff"))
