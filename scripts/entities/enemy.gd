class_name GrayboxEnemy
extends CharacterBody2D

const STATUS_EFFECT_VISUAL_SCENE := preload("res://scenes/effects/enemy_status_effect.tscn")
const UI_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")
const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const BLOOD_ENEMY_SCENE_PATH := "res://scenes/entities/enemy.tscn"
const REQUIRED_BLOOD_ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"attack", &"death"]

signal defeated(enemy: GrayboxEnemy, drop_position: Vector2)
signal damaged(enemy: GrayboxEnemy, amount: float, is_critical: bool, hit_position: Vector2)

var target: Node2D
var room_bounds := Rect2()
var room_environment: GrayboxRoomVisual
var max_health := 15.0
var health := 15.0
var contact_damage := 1.0
var move_speed := 82.0
var is_elite := false
var _attack_distance := 48.0
var _attack_timer := 0.0
var _hit_flash := 0.0
var _dying := false
var archetype: Resource
var _sprite: AnimatedSprite2D
var _animation_player: AnimationPlayer
var _visual_animation := ""
var _visual_lock_timer := 0.0
var _frost_remaining := 0.0
var _frost_multiplier := 1.0
var _burn_remaining := 0.0
var _burn_damage_per_second := 0.0
var _burn_tick_timer := 0.0
var _navigation_route := PackedVector2Array()
var _navigation_goal := Vector2(INF, INF)
var _status_effect_visual: EnemyStatusEffectVisual
var _authored_visual_valid := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sprite = get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	_animation_player = get_node_or_null("VisualRoot/AnimationPlayer") as AnimationPlayer
	if scene_file_path == BLOOD_ENEMY_SCENE_PATH:
		_authored_visual_valid = _validate_authored_sprite_animations(REQUIRED_BLOOD_ANIMATIONS, "血怪")
		if _authored_visual_valid:
			_play_visual_animation("idle", true)
	_status_effect_visual = STATUS_EFFECT_VISUAL_SCENE.instantiate() as EnemyStatusEffectVisual
	_status_effect_visual.name = "StatusEffectVisual"
	add_child(_status_effect_visual)
	add_to_group("room_enemies")


func _validate_authored_sprite_animations(required_animations: Array[StringName], owner_label: String) -> bool:
	return ANIMATION_VALIDATOR.require_animations(_sprite, required_animations, owner_label)


func configure(player: GrayboxPlayer, bounds: Rect2, room_number: int, elite: bool = false, config: Resource = null) -> void:
	target = player
	room_bounds = bounds
	archetype = config
	if is_instance_valid(archetype) and archetype.has_method("health_for_room"):
		max_health = float(archetype.call("health_for_room", room_number, elite))
		contact_damage = float(archetype.call("damage_for_room", room_number, elite))
		move_speed = float(archetype.get("move_speed"))
		_attack_distance = float(archetype.get("attack_distance"))
	else:
		max_health = 15.0 + 3.0 * float(maxi(0, room_number - 1))
		contact_damage = 1.0 + 0.2 * float(maxi(0, room_number - 1))
	is_elite = elite
	if is_elite:
		if not is_instance_valid(archetype):
			max_health *= 3.0
			contact_damage *= 3.0
		_attack_distance = maxf(_attack_distance, 58.0)
		var elite_scale := 1.28 if not is_instance_valid(archetype) else float(archetype.get("elite_visual_scale"))
		scale = Vector2.ONE * elite_scale
	health = max_health


func set_room_environment(environment: GrayboxRoomVisual) -> void:
	room_environment = environment
	_navigation_route.clear()
	_navigation_goal = Vector2(INF, INF)


func _steer_around_obstacles(desired_direction: Vector2, clearance: float = 27.0, look_ahead: float = 76.0) -> Vector2:
	if desired_direction.is_zero_approx():
		return Vector2.ZERO
	var desired := desired_direction.normalized()
	if not is_instance_valid(room_environment):
		return desired
	# 部分远程怪和岩浆怪只传入单位方向；把它延长为前方导航目标，避免长度1时漏掉墙壁。
	var navigation_distance := look_ahead * 4.0 if desired_direction.length() <= 2.0 else desired_direction.length()
	var target_position := global_position + desired * navigation_distance
	# 导航目标也必须落在内侧墙体之后的可活动区域，否则单位方向追击会把边界
	# 当成下一段路线目标，在墙边反复改变方向。
	var navigation_bounds := room_environment.get_playable_rect(clearance).grow(-1.0)
	target_position.x = clampf(target_position.x, navigation_bounds.position.x, navigation_bounds.end.x)
	target_position.y = clampf(target_position.y, navigation_bounds.position.y, navigation_bounds.end.y)
	if room_environment.is_path_clear(global_position, target_position, clearance):
		_navigation_route.clear()
		_navigation_goal = target_position
		return desired
	var goal_changed := not _navigation_goal.is_finite() or _navigation_goal.distance_to(target_position) > 96.0
	if _navigation_route.is_empty() or goal_changed:
		_navigation_route = room_environment.build_obstacle_bypass_route(global_position, target_position, clearance)
		_navigation_goal = target_position
	while not _navigation_route.is_empty() and global_position.distance_to(_navigation_route[0]) <= 24.0:
		_navigation_route.remove_at(0)
	if not _navigation_route.is_empty():
		return (_navigation_route[0] - global_position).normalized()
	# 极端的多障碍组合可能暂时没有完整的两角路线，保留低频局部避障兜底。
	return room_environment.steer_direction(global_position, desired, clearance, look_ahead)


func _physics_process(delta: float) -> void:
	if _dying or not is_instance_valid(target):
		return

	_update_status_effects(delta)
	if _dying:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta * _frost_multiplier)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	_update_external_sprite_feedback()
	var offset := target.global_position - global_position
	if offset.length() > _attack_distance:
		velocity = _steer_around_obstacles(offset) * move_speed * _frost_multiplier
		move_and_slide()
		global_position.x = clampf(global_position.x, room_bounds.position.x + 20.0, room_bounds.end.x - 20.0)
		global_position.y = clampf(global_position.y, room_bounds.position.y + 20.0, room_bounds.end.y - 20.0)
	else:
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			if is_instance_valid(_sprite) and absf(offset.x) > 0.01:
				_sprite.flip_h = offset.x < 0.0
			target.take_damage(contact_damage)
			_attack_timer = 1.0
			_visual_lock_timer = maxf(_visual_lock_timer, _animation_duration(&"attack"))
			_play_visual_animation("attack", true)
	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")
	queue_redraw()


func apply_frost(speed_multiplier: float, duration: float) -> void:
	if _dying:
		return
	_frost_multiplier = minf(_frost_multiplier, clampf(speed_multiplier, 0.2, 1.0))
	_frost_remaining = maxf(_frost_remaining, duration)
	_sync_status_effect_visual()
	queue_redraw()


func apply_burn(total_damage: float, duration: float) -> void:
	if _dying or total_damage <= 0.0 or duration <= 0.0:
		return
	_burn_remaining = maxf(_burn_remaining, duration)
	_burn_damage_per_second = maxf(_burn_damage_per_second, total_damage / duration)
	_burn_tick_timer = minf(_burn_tick_timer, 0.25)
	_sync_status_effect_visual()
	queue_redraw()


func get_action_speed_multiplier() -> float:
	return _frost_multiplier


func _update_status_effects(delta: float) -> void:
	if _frost_remaining > 0.0:
		_frost_remaining = maxf(0.0, _frost_remaining - delta)
		if _frost_remaining <= 0.0:
			_frost_multiplier = 1.0
	if _burn_remaining <= 0.0:
		_burn_damage_per_second = 0.0
		_sync_status_effect_visual()
		return
	_burn_remaining = maxf(0.0, _burn_remaining - delta)
	_burn_tick_timer -= delta
	if _burn_tick_timer <= 0.0:
		_burn_tick_timer += 0.5
		take_damage(_burn_damage_per_second * 0.5, false)
	_sync_status_effect_visual()


func _sync_status_effect_visual() -> void:
	if is_instance_valid(_status_effect_visual):
		_status_effect_visual.set_states(_burn_remaining > 0.0 and not _dying, _frost_remaining > 0.0 and not _dying)


func take_damage(amount: float, is_critical: bool = false) -> void:
	if _dying:
		return
	var number_offset := -38.0 if is_elite else -27.0
	damaged.emit(self, amount, is_critical, global_position + Vector2(0.0, number_offset))
	health = maxf(0.0, health - amount)
	_hit_flash = 0.12
	_update_external_sprite_feedback()
	_visual_lock_timer = maxf(_visual_lock_timer, 0.12)
	_play_visual_animation("hit", true)
	queue_redraw()
	if health <= 0.0:
		_dying = true
		_sync_status_effect_visual()
		velocity = Vector2.ZERO
		_hit_flash = 0.0
		_update_external_sprite_feedback()
		var collision_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
		if is_instance_valid(collision_shape):
			collision_shape.set_deferred("disabled", true)
		_play_visual_animation("death", true)
		defeated.emit(self, global_position)
		_finish_death_animation()


func _finish_death_animation() -> void:
	await get_tree().create_timer(maxf(0.1, _animation_duration(&"death")), false).timeout
	if is_instance_valid(self):
		queue_free()


func _play_visual_animation(animation_name: String, force: bool = false) -> void:
	if _authored_visual_valid and is_instance_valid(_sprite) and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation_name):
		if force or _visual_animation != animation_name:
			_visual_animation = animation_name
			_sprite.play(StringName(animation_name))
		return
	if not is_instance_valid(_animation_player) or not _animation_player.has_animation(animation_name):
		return
	if force or _visual_animation != animation_name:
		_visual_animation = animation_name
		_animation_player.play(animation_name)


func _animation_duration(animation_name: StringName) -> float:
	if not _authored_visual_valid or not is_instance_valid(_sprite) or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(animation_name):
		return 0.0
	var frame_count := _sprite.sprite_frames.get_frame_count(animation_name)
	var speed := _sprite.sprite_frames.get_animation_speed(animation_name)
	return float(frame_count) / maxf(0.01, speed * absf(_sprite.speed_scale))


func _has_external_visual() -> bool:
	return _authored_visual_valid and is_instance_valid(_sprite) and _sprite.visible


func _update_external_sprite_feedback() -> void:
	if not is_instance_valid(_sprite):
		return
	_sprite.modulate = Color(1.0, 0.22, 0.22) if _hit_flash > 0.0 else Color.WHITE


func _draw() -> void:
	var normal_color := Color("#9259df") if is_elite else Color("#df5266")
	var body_color := Color("#fff0aa") if _hit_flash > 0.0 else normal_color
	var has_external_visual := _has_external_visual()
	if not has_external_visual:
		if is_elite:
			draw_circle(Vector2(0.0, 2.0), 29.0, Color(0.78, 0.46, 1.0, 0.16))
			draw_circle(Vector2(0.0, 2.0), 29.0, Color("#d59cff"), false, 3.0, true)
		draw_circle(Vector2(0.0, 8.0), 22.0, body_color)
		draw_circle(Vector2(-12.0, -5.0), 15.0, body_color)
		draw_circle(Vector2(12.0, -5.0), 15.0, body_color)
		draw_circle(Vector2(-8.0, -4.0), 3.0, Color("#161b28"))
		draw_circle(Vector2(8.0, -4.0), 3.0, Color("#161b28"))
	if not _dying:
		var ratio := health / max_health
		var health_bar_y := -64.0 if has_external_visual else -34.0
		draw_rect(Rect2(-24.0, health_bar_y, 48.0, 6.0), Color(0.08, 0.1, 0.14, 0.85))
		draw_rect(Rect2(-23.0, health_bar_y + 1.0, 46.0 * ratio, 4.0), Color("#75e286"))
		if is_elite:
			_draw_elite_marker(Vector2(0.0, health_bar_y - 13.0))


func _draw_elite_marker(center: Vector2, outer_radius: float = 9.0) -> void:
	var points := PackedVector2Array()
	for point_index in range(10):
		var point_radius := outer_radius if point_index % 2 == 0 else outer_radius * 0.44
		var angle := -PI * 0.5 + PI * float(point_index) / 5.0
		points.append(center + Vector2.from_angle(angle) * point_radius)
	draw_colored_polygon(points, Color("#ffd34e"))
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, Color("#6e3c16"), 2.0, true)
