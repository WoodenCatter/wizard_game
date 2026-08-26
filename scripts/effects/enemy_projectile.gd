class_name EnemyProjectile
extends Node2D

enum Kind { ORB, ARROW }

const EFFECT_TEXTURE := preload("res://assets/effects/enemy/enemy_attack_effects_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")

var kind := Kind.ORB
var direction := Vector2.RIGHT
var speed := 300.0
var damage := 1.0
var max_distance := 720.0
var room_bounds := Rect2()
var target: Node2D
var room_environment: GrayboxRoomVisual
var projectile_color := Color("#b57aff")
var radius := 9.0
var _travelled := 0.0
var _previous_position := Vector2.ZERO
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 4
	add_to_group("combat_effects")
	add_to_group("enemy_projectiles")
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(EFFECT_TEXTURE, [
		{"name": &"orb", "speed": 10.0, "loop": true},
		{"name": &"arrow", "speed": 10.0, "loop": true},
		{"name": &"slam", "speed": 10.0, "loop": false},
	])
	_previous_position = global_position
	_apply_projectile_visual()
	queue_redraw()


func configure(
		projectile_kind: Kind,
		start_position: Vector2,
		travel_direction: Vector2,
		travel_speed: float,
		damage_value: float,
		bounds: Rect2,
		target_player: Node2D,
		distance_limit: float = 720.0,
		color: Color = Color("#b57aff"),
		environment: GrayboxRoomVisual = null
) -> void:
	kind = projectile_kind
	global_position = start_position
	direction = travel_direction.normalized()
	speed = travel_speed
	damage = damage_value
	room_bounds = bounds
	target = target_player
	projectile_color = color
	room_environment = environment
	radius = 7.0 if kind == Kind.ARROW else 9.0
	max_distance = _distance_to_first_wall(maxf(distance_limit, room_bounds.size.length() * 2.0))
	rotation = direction.angle()
	_previous_position = global_position
	_apply_projectile_visual()
	queue_redraw()


func _apply_projectile_visual() -> void:
	if not is_instance_valid(_sprite) or _sprite.sprite_frames == null:
		return
	if kind == Kind.ARROW:
		_sprite.scale = Vector2.ONE * 0.13
		_sprite.play(&"arrow")
	else:
		_sprite.scale = Vector2.ONE * 0.10
		_sprite.play(&"orb")


func _physics_process(delta: float) -> void:
	_previous_position = global_position
	var segment_start := global_position
	var movement := direction * speed * delta
	var segment_end := segment_start + movement
	var wall_hit := {}
	if is_instance_valid(room_environment):
		wall_hit = room_environment.raycast_environment(segment_start, direction, movement.length(), radius)
		if bool(wall_hit.get("hit", false)):
			segment_end = Vector2(wall_hit.position)
	if is_instance_valid(target):
		var closest := Geometry2D.get_closest_point_to_segment(target.global_position, segment_start, segment_end)
		if closest.distance_to(target.global_position) <= radius + 20.0:
			global_position = closest
			target.take_damage(damage)
			queue_free()
			return
	global_position = segment_end
	_travelled += segment_start.distance_to(segment_end)
	if bool(wall_hit.get("hit", false)):
		queue_free()
		return
	if not room_bounds.grow(-radius).has_point(global_position):
		queue_free()
		return
	queue_redraw()


func _distance_to_first_wall(trace_limit: float) -> float:
	if is_instance_valid(room_environment):
		var hit := room_environment.raycast_environment(global_position, direction, trace_limit, radius)
		return float(hit.get("distance", trace_limit))
	var bounds := room_bounds.grow(-radius)
	var distance_x := INF
	var distance_y := INF
	if direction.x > 0.0001:
		distance_x = (bounds.end.x - global_position.x) / direction.x
	elif direction.x < -0.0001:
		distance_x = (bounds.position.x - global_position.x) / direction.x
	if direction.y > 0.0001:
		distance_y = (bounds.end.y - global_position.y) / direction.y
	elif direction.y < -0.0001:
		distance_y = (bounds.position.y - global_position.y) / direction.y
	return maxf(0.0, minf(trace_limit, minf(distance_x, distance_y)))


func _draw() -> void:
	if is_instance_valid(_sprite) and _sprite.sprite_frames != null:
		return
	if kind == Kind.ARROW:
		draw_line(Vector2(-22.0, 0.0), Vector2(10.0, 0.0), Color("#d8b47a"), 4.0, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(15.0, 0.0), Vector2(5.0, -7.0), Vector2(5.0, 7.0),
		]), projectile_color)
		draw_line(Vector2(-20.0, 0.0), Vector2(-27.0, -6.0), projectile_color, 2.0, true)
		draw_line(Vector2(-20.0, 0.0), Vector2(-27.0, 6.0), projectile_color, 2.0, true)
		return
	draw_line(to_local(_previous_position), Vector2.ZERO, Color(projectile_color, 0.24), 5.0, true)
	draw_circle(Vector2.ZERO, radius + 4.0, Color(projectile_color, 0.16))
	draw_circle(Vector2.ZERO, radius, projectile_color)
	draw_circle(Vector2(-2.5, -2.5), 3.0, Color("#ffffff"))
