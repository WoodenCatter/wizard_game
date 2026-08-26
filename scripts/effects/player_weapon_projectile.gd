class_name PlayerWeaponProjectile
extends Node2D

const EFFECT_TEXTURE := preload("res://assets/effects/weapons/stardust_projectile_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")

var direction := Vector2.RIGHT
var speed := 520.0
var damage := 2.0
var is_critical := false
var radius := 8.0
var room_bounds := Rect2()
var room_environment: GrayboxRoomVisual
var _impacting := false
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4
	add_to_group("combat_effects")
	add_to_group("player_projectiles")
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(EFFECT_TEXTURE, [
		{"name": &"fly", "speed": 12.0, "loop": true},
		{"name": &"impact", "speed": 14.0, "loop": false},
	], 6)
	_sprite.scale = Vector2.ONE * 0.12
	_sprite.play(&"fly")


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

	var hit_enemy := _first_enemy_on_segment(segment_start, segment_end)
	if is_instance_valid(hit_enemy):
		var hit_point := Geometry2D.get_closest_point_to_segment(hit_enemy.global_position, segment_start, segment_end)
		global_position = hit_point
		hit_enemy.take_damage(damage, is_critical)
		_start_impact()
		return

	global_position = segment_end
	if bool(wall_hit.get("hit", false)) or not room_bounds.grow(-radius).has_point(global_position):
		_start_impact()


func _first_enemy_on_segment(segment_start: Vector2, segment_end: Vector2) -> GrayboxEnemy:
	var nearest: GrayboxEnemy
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("room_enemies"):
		var enemy := node as GrayboxEnemy
		if not is_instance_valid(enemy) or bool(enemy.get("_dying")):
			continue
		var closest := Geometry2D.get_closest_point_to_segment(enemy.global_position, segment_start, segment_end)
		if closest.distance_to(enemy.global_position) > radius + 20.0:
			continue
		var along := segment_start.distance_to(closest)
		if along < nearest_distance:
			nearest_distance = along
			nearest = enemy
	return nearest


func _start_impact() -> void:
	if _impacting:
		return
	_impacting = true
	set_physics_process(false)
	rotation = 0.0
	_sprite.scale = Vector2.ONE * 0.15
	_sprite.play(&"impact")
	await get_tree().create_timer(0.44, false).timeout
	if is_instance_valid(self):
		queue_free()
