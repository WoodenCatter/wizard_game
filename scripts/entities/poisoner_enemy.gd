class_name PoisonerEnemy
extends GrayboxEnemy

const POISON_BOTTLE_SCENE := preload("res://scenes/effects/poison_bottle_projectile.tscn")
const ATTACK_RANGE := 455.0
const COMFORT_MIN := 220.0
const COMFORT_MAX := 350.0
const ATTACK_INTERVAL := 3.4
const BOTTLE_FLIGHT_DURATION := 1.0
const POISON_RADIUS := 62.0
const POISON_DURATION := 6.0
const POISON_TICK_INTERVAL := 0.5
const ELITE_BOTTLE_COUNT_RANGE := Vector2i(3, 5)
const ELITE_LANDING_DISTANCE_RANGE := Vector2(92.0, 230.0)
const ELITE_LANDING_MIN_SEPARATION := POISON_RADIUS * 1.8
const REQUIRED_VISUAL_ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"attack", &"death"]

var _strafe_sign := 1.0
var _strafe_change_timer := 1.5
var _throw_flash := 0.0


func _ready() -> void:
	super._ready()
	_authored_visual_valid = _validate_authored_sprite_animations(REQUIRED_VISUAL_ANIMATIONS, "毒师")
	if _authored_visual_valid:
		_play_visual_animation("idle", true)


func configure(player: GrayboxPlayer, bounds: Rect2, room_number: int, elite: bool = false, config: Resource = null) -> void:
	super.configure(player, bounds, room_number, elite, config)
	move_speed = 91.0
	_attack_timer = 0.9


func _physics_process(delta: float) -> void:
	if _dying or not is_instance_valid(target):
		return
	_update_status_effects(delta)
	if _dying:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta * _frost_multiplier)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	_throw_flash = maxf(0.0, _throw_flash - delta)
	_strafe_change_timer -= delta * _frost_multiplier
	if _strafe_change_timer <= 0.0:
		_strafe_change_timer = randf_range(1.35, 2.25)
		_strafe_sign *= -1.0

	var offset := target.global_position - global_position
	var distance := offset.length()
	var toward := offset.normalized() if distance > 0.01 else Vector2.RIGHT
	var movement_direction := Vector2.ZERO
	if distance < COMFORT_MIN:
		movement_direction = -toward
	elif distance > COMFORT_MAX:
		movement_direction = toward
	else:
		movement_direction = toward.orthogonal() * _strafe_sign
		movement_direction += toward * clampf((distance - 285.0) / 190.0, -0.32, 0.32)
	velocity = _steer_around_obstacles(movement_direction) * move_speed * _frost_multiplier
	move_and_slide()
	_clamp_to_room(24.0)

	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if _attack_timer <= 0.0 and distance <= ATTACK_RANGE:
		if is_instance_valid(_sprite):
			_sprite.flip_h = toward.x < 0.0
		_throw_bottle(toward)
		_attack_timer = ATTACK_INTERVAL
		_throw_flash = 0.30
		_visual_lock_timer = maxf(0.55, _animation_duration(&"attack"))
		_play_visual_animation("attack", true)
	elif _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")
	_update_external_sprite_feedback()
	queue_redraw()


func _throw_bottle(aim_direction: Vector2) -> void:
	var bottle_count := randi_range(ELITE_BOTTLE_COUNT_RANGE.x, ELITE_BOTTLE_COUNT_RANGE.y) if is_elite else 1
	var chosen_landings: Array[Vector2] = []
	for _bottle_index in range(bottle_count):
		var landing_position := _choose_poison_landing_position(chosen_landings, is_elite)
		chosen_landings.append(landing_position)
		_spawn_poison_bottle(aim_direction, landing_position)


func _spawn_poison_bottle(aim_direction: Vector2, landing_position: Vector2) -> void:
	var start_position := global_position + aim_direction * 22.0 + Vector2(0.0, -30.0)
	var bottle := POISON_BOTTLE_SCENE.instantiate() as PoisonBottleProjectile
	get_parent().add_child(bottle)
	bottle.configure(
		start_position,
		landing_position,
		BOTTLE_FLIGHT_DURATION,
		POISON_RADIUS,
		POISON_DURATION,
		maxf(0.35, contact_damage * 0.45),
		POISON_TICK_INTERVAL,
		target
	)


func _choose_poison_landing_position(chosen_landings: Array[Vector2] = [], use_elite_spread: bool = false) -> Vector2:
	var safe_bounds := room_bounds.grow(-(POISON_RADIUS + 14.0))
	var min_distance := ELITE_LANDING_DISTANCE_RANGE.x if use_elite_spread else 52.0
	var max_distance := ELITE_LANDING_DISTANCE_RANGE.y if use_elite_spread else 138.0
	var minimum_separation := ELITE_LANDING_MIN_SEPARATION if use_elite_spread else 0.0
	var best_candidate := Vector2(INF, INF)
	var best_separation := -INF
	for _attempt in range(48 if use_elite_spread else 16):
		var offset := Vector2.from_angle(randf_range(0.0, TAU)) * randf_range(min_distance, max_distance)
		var candidate := target.global_position + offset
		candidate.x = clampf(candidate.x, safe_bounds.position.x, safe_bounds.end.x)
		candidate.y = clampf(candidate.y, safe_bounds.position.y, safe_bounds.end.y)
		if is_instance_valid(room_environment) and not room_environment.is_point_clear(candidate, POISON_RADIUS * 0.58):
			continue
		var nearest_landing_distance := INF
		for chosen_position in chosen_landings:
			nearest_landing_distance = minf(nearest_landing_distance, candidate.distance_to(chosen_position))
		if chosen_landings.is_empty() or nearest_landing_distance >= minimum_separation:
			return candidate
		if nearest_landing_distance > best_separation:
			best_separation = nearest_landing_distance
			best_candidate = candidate
	# 靠近墙角或障碍物过多时，使用本轮候选中与其他毒圈距离最远的位置。
	if best_candidate.is_finite():
		return best_candidate
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var fallback: Vector2 = target.global_position + Vector2(direction) * 76.0
		fallback.x = clampf(fallback.x, safe_bounds.position.x, safe_bounds.end.x)
		fallback.y = clampf(fallback.y, safe_bounds.position.y, safe_bounds.end.y)
		if not is_instance_valid(room_environment) or room_environment.is_point_clear(fallback, 32.0):
			return fallback
	return Vector2(
		clampf(target.global_position.x, safe_bounds.position.x, safe_bounds.end.x),
		clampf(target.global_position.y, safe_bounds.position.y, safe_bounds.end.y)
	)


func _clamp_to_room(margin: float) -> void:
	global_position.x = clampf(global_position.x, room_bounds.position.x + margin, room_bounds.end.x - margin)
	global_position.y = clampf(global_position.y, room_bounds.position.y + margin, room_bounds.end.y - margin)


func _draw() -> void:
	draw_ellipse(Vector2(0.0, 21.0), 23.0, 8.0, Color(0.0, 0.0, 0.0, 0.28))
	if _has_external_visual():
		_draw_health_bar(-58.0)
		return
	var robe_color := Color("#fff1a8") if _hit_flash > 0.0 else Color("#33452a")
	draw_colored_polygon(PackedVector2Array([
		Vector2(-20.0, 24.0), Vector2(20.0, 24.0), Vector2(13.0, -9.0), Vector2(-13.0, -9.0),
	]), robe_color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-17.0, -9.0), Vector2(17.0, -9.0), Vector2(0.0, -34.0),
	]), Color("#192218"))
	draw_circle(Vector2(-6.0, -9.0), 2.5, Color("#baff39"))
	draw_circle(Vector2(6.0, -9.0), 2.5, Color("#baff39"))
	draw_circle(Vector2(24.0, 2.0), 8.0, Color("#2a5130"))
	draw_circle(Vector2(24.0, 4.0), 5.0, Color("#83d62f"))
	if _throw_flash > 0.0:
		draw_circle(Vector2(24.0, 2.0), 15.0, Color(0.42, 1.0, 0.18, _throw_flash * 0.75))
	_draw_health_bar(-42.0)


func _draw_health_bar(y_position: float) -> void:
	if _dying:
		return
	var ratio := health / maxf(0.01, max_health)
	draw_rect(Rect2(-24.0, y_position, 48.0, 6.0), Color(0.08, 0.1, 0.14, 0.85))
	draw_rect(Rect2(-23.0, y_position + 1.0, 46.0 * ratio, 4.0), Color("#75e286"))
	if is_elite:
		_draw_elite_marker(Vector2(0.0, y_position - 13.0))
