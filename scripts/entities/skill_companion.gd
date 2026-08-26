class_name SkillCompanion
extends CharacterBody2D

signal died

const ATTACK_INTERVAL := 1.45
const ATTACK_DISTANCE := 48.0
const RETREAT_DURATION := 0.48
const VISUAL_TEXTURE := preload("res://assets/characters/companion/knight_companion_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")
const UI_FONT := preload("res://assets/fonts/MaShanZheng/MaShanZheng-Regular.ttf")

var target_player: GrayboxPlayer
var room_environment: GrayboxRoomVisual
var room_bounds := Rect2()
var max_health := 20.0
var health := 20.0
var damage := 8.0
var move_speed := 178.0
var _attack_timer := 0.0
var _retreat_timer := 0.0
var _retreat_direction := Vector2.LEFT
var _dead := false
var _hit_flash := 0.0
var _swing_flash := 0.0
var _navigation_route := PackedVector2Array()
var _navigation_goal := Vector2(INF, INF)
var _sprite: AnimatedSprite2D
var _visual_animation := &""
var _visual_lock_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 2
	add_to_group("skill_companions")
	_sprite = get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if is_instance_valid(_sprite):
		_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(VISUAL_TEXTURE, [
			{"name": &"idle", "speed": 5.0, "loop": true},
			{"name": &"walk", "speed": 8.0, "loop": true},
			{"name": &"attack", "speed": 9.0, "loop": false},
			{"name": &"death", "speed": 6.0, "loop": false},
		])
		_play_visual_animation(&"idle", true)
	queue_redraw()


func configure(player: GrayboxPlayer, bounds: Rect2, environment: GrayboxRoomVisual, health_value: float, damage_value: float) -> void:
	target_player = player
	room_bounds = bounds
	room_environment = environment
	max_health = maxf(1.0, health_value)
	health = max_health
	damage = maxf(0.0, damage_value)
	_navigation_route.clear()
	_navigation_goal = Vector2(INF, INF)


func update_room_context(bounds: Rect2, environment: GrayboxRoomVisual) -> void:
	room_bounds = bounds
	room_environment = environment
	_navigation_route.clear()
	_navigation_goal = Vector2(INF, INF)
	if is_instance_valid(target_player):
		global_position = _safe_near_player_position()
	velocity = Vector2.ZERO


func take_damage(amount: float) -> void:
	if _dead or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_hit_flash = 0.16
	_update_external_sprite_feedback()
	queue_redraw()
	if health <= 0.0:
		_dead = true
		velocity = Vector2.ZERO
		var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if is_instance_valid(collision):
			collision.set_deferred("disabled", true)
		_hit_flash = 0.0
		if is_instance_valid(_sprite):
			_sprite.modulate = Color.WHITE
		_play_visual_animation(&"death", true)
		died.emit()
		await get_tree().create_timer(maxf(0.45, _animation_duration(&"death")), false).timeout
		if is_instance_valid(self):
			queue_free()


func _physics_process(delta: float) -> void:
	if _dead or not is_instance_valid(target_player):
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_retreat_timer = maxf(0.0, _retreat_timer - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_swing_flash = maxf(0.0, _swing_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	var nearest := _nearest_enemy()
	if not is_instance_valid(nearest):
		_move_toward_player()
	elif _retreat_timer > 0.0:
		velocity = _steered(_retreat_direction) * move_speed
	elif _attack_timer > 0.0:
		var player_offset := target_player.global_position - global_position
		velocity = _steered(player_offset) * move_speed * 0.72 if player_offset.length() > 115.0 else Vector2.ZERO
	else:
		var enemy_offset: Vector2 = nearest.global_position - global_position
		if enemy_offset.length() <= ATTACK_DISTANCE:
			nearest.take_damage(damage)
			_attack_timer = ATTACK_INTERVAL
			_retreat_timer = RETREAT_DURATION
			_retreat_direction = (global_position - nearest.global_position).normalized()
			if _retreat_direction.is_zero_approx():
				_retreat_direction = Vector2.LEFT
			_swing_flash = 0.22
			_visual_lock_timer = maxf(_visual_lock_timer, _animation_duration(&"attack"))
			_play_visual_animation(&"attack", true)
			velocity = _steered(_retreat_direction) * move_speed
		else:
			velocity = _steered(enemy_offset) * move_speed
	move_and_slide()
	global_position.x = clampf(global_position.x, room_bounds.position.x + 25.0, room_bounds.end.x - 25.0)
	global_position.y = clampf(global_position.y, room_bounds.position.y + 25.0, room_bounds.end.y - 25.0)
	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if _visual_lock_timer <= 0.0:
		_play_visual_animation(&"walk" if velocity.length() > 1.0 else &"idle")
	_update_external_sprite_feedback()
	queue_redraw()


func _move_toward_player() -> void:
	var offset := target_player.global_position - global_position
	velocity = _steered(offset) * move_speed * 0.82 if offset.length() > 92.0 else Vector2.ZERO


func _nearest_enemy() -> GrayboxEnemy:
	var nearest: GrayboxEnemy
	var nearest_distance := INF
	for node in get_tree().get_nodes_in_group("room_enemies"):
		var enemy := node as GrayboxEnemy
		if not is_instance_valid(enemy) or bool(enemy.get("_dying")):
			continue
		var distance := global_position.distance_squared_to(enemy.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = enemy
	return nearest


func _steered(direction: Vector2) -> Vector2:
	if direction.is_zero_approx():
		return Vector2.ZERO
	var desired := direction.normalized()
	if not is_instance_valid(room_environment):
		return desired
	# 撤退向量通常只有单位长度，不需要为一步短移动建立整条绕墙路线。
	if direction.length() <= 8.0:
		return desired if room_environment.can_move_toward(global_position, desired, 30.0, 24.0) else room_environment.steer_direction(global_position, desired, 24.0, 54.0)
	var target_position := global_position + direction
	if room_environment.is_path_clear(global_position, target_position, 25.0):
		_navigation_route.clear()
		_navigation_goal = target_position
		return desired
	var goal_changed := not _navigation_goal.is_finite() or _navigation_goal.distance_to(target_position) > 96.0
	if _navigation_route.is_empty() or goal_changed:
		_navigation_route = room_environment.build_obstacle_bypass_route(global_position, target_position, 25.0)
		_navigation_goal = target_position
	while not _navigation_route.is_empty() and global_position.distance_to(_navigation_route[0]) <= 24.0:
		_navigation_route.remove_at(0)
	if not _navigation_route.is_empty():
		return (_navigation_route[0] - global_position).normalized()
	return room_environment.steer_direction(global_position, desired, 24.0, 68.0)


func _safe_near_player_position() -> Vector2:
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var candidate: Vector2 = target_player.global_position + Vector2(direction) * 70.0
		if not is_instance_valid(room_environment) or room_environment.is_point_clear(candidate, 28.0):
			return candidate
	return target_player.global_position


func _play_visual_animation(animation_name: StringName, force: bool = false) -> void:
	if not is_instance_valid(_sprite) or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(animation_name):
		return
	if force or _visual_animation != animation_name:
		_visual_animation = animation_name
		_sprite.play(animation_name)


func _animation_duration(animation_name: StringName) -> float:
	if not is_instance_valid(_sprite) or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(animation_name):
		return 0.0
	var frame_count := _sprite.sprite_frames.get_frame_count(animation_name)
	var speed := _sprite.sprite_frames.get_animation_speed(animation_name)
	return float(frame_count) / maxf(0.01, speed * absf(_sprite.speed_scale))


func _has_external_visual() -> bool:
	return is_instance_valid(_sprite) and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"idle")


func _update_external_sprite_feedback() -> void:
	if is_instance_valid(_sprite):
		_sprite.modulate = Color(1.0, 0.25, 0.25) if _hit_flash > 0.0 else Color.WHITE


func _draw() -> void:
	draw_ellipse(Vector2(0.0, 20.0), 22.0, 7.0, Color(0.0, 0.0, 0.0, 0.28))
	if not _has_external_visual():
		var armor := Color("#fff0aa") if _hit_flash > 0.0 else Color("#87a5c9")
		draw_rect(Rect2(-15.0, -5.0, 30.0, 31.0), armor)
		draw_circle(Vector2(0.0, -15.0), 14.0, Color("#b9cbe0"))
		draw_rect(Rect2(-14.0, -20.0, 28.0, 9.0), Color("#506986"))
		draw_line(Vector2(-8.0, -13.0), Vector2(8.0, -13.0), Color("#24344d"), 3.0, true)
		draw_rect(Rect2(-25.0, -1.0, 13.0, 24.0), Color("#3e5878"))
		draw_line(Vector2(17.0, 18.0), Vector2(27.0, -18.0), Color("#e2e7ee"), 4.0 if _swing_flash <= 0.0 else 7.0, true)
		draw_line(Vector2(22.0, 0.0), Vector2(31.0, 3.0), Color("#9b6a3c"), 4.0, true)
	if not _dead:
		var ratio := health / maxf(0.01, max_health)
		draw_rect(Rect2(-25.0, -39.0, 50.0, 6.0), Color(0.08, 0.1, 0.14, 0.88))
		draw_rect(Rect2(-24.0, -38.0, 48.0 * ratio, 4.0), Color("#78c6ff"))
		draw_string(UI_FONT, Vector2(-17.0, -46.0), "仆从", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color("#c9e8ff"))
