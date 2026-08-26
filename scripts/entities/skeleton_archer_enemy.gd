class_name SkeletonArcherEnemy
extends GrayboxEnemy

enum AttackState { POSITIONING, TELEGRAPH, BURST, COOLDOWN }

const PROJECTILE_SCENE := preload("res://scenes/effects/enemy_projectile.tscn")
const VISUAL_TEXTURE := preload("res://assets/enemies/animated/skeleton_archer_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")
const ATTACK_RANGE_MIN := 260.0
const ATTACK_RANGE_MAX := 490.0
const TELEGRAPH_DURATION := 1.0
const ATTACK_COOLDOWN := 1.85
const ARROW_SPEED := 760.0
const BASE_DAMAGE_MULTIPLIER := 2.0
const ELITE_ARROW_COUNT := 10
const ELITE_ARROW_INTERVAL := 0.18
const ELITE_ARROW_DAMAGE_MULTIPLIER := 2.0

var attack_state := AttackState.POSITIONING
var _state_timer := 0.0
var locked_direction := Vector2.RIGHT
var locked_trajectory_end := Vector2.ZERO
var _strafe_sign := 1.0


func _ready() -> void:
	super._ready()
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(VISUAL_TEXTURE, [
		{"name": &"idle", "speed": 5.0, "loop": true},
		{"name": &"walk", "speed": 8.0, "loop": true},
		{"name": &"attack", "speed": 4.0, "loop": false},
		{"name": &"death", "speed": 7.0, "loop": false},
	])
	_play_visual_animation("idle", true)


func configure(player: GrayboxPlayer, bounds: Rect2, room_number: int, elite: bool = false, config: Resource = null) -> void:
	super.configure(player, bounds, room_number, elite, config)
	# 弓箭有完整预警轨迹，基础单箭伤害设为黑暗法师单颗弹丸的2倍。
	contact_damage *= BASE_DAMAGE_MULTIPLIER
	move_speed = 90.0
	attack_state = AttackState.POSITIONING
	_state_timer = 0.35


func _physics_process(delta: float) -> void:
	if _dying or not is_instance_valid(target):
		return
	_update_status_effects(delta)
	if _dying:
		return
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	var offset := target.global_position - global_position
	var distance := offset.length()
	var toward := offset.normalized() if distance > 0.01 else Vector2.RIGHT
	match attack_state:
		AttackState.TELEGRAPH:
			velocity = Vector2.ZERO
			_state_timer = maxf(0.0, _state_timer - delta * _frost_multiplier)
			if _state_timer <= 0.0:
				_fire_locked_arrow()
				if is_elite:
					attack_state = AttackState.BURST
					_state_timer = ELITE_ARROW_INTERVAL * float(ELITE_ARROW_COUNT - 1) + 0.08
					_visual_lock_timer = maxf(_visual_lock_timer, _animation_duration(&"attack"))
					_play_visual_animation("attack", true)
				else:
					attack_state = AttackState.COOLDOWN
					_state_timer = ATTACK_COOLDOWN
		AttackState.BURST:
			velocity = Vector2.ZERO
			_state_timer = maxf(0.0, _state_timer - delta * _frost_multiplier)
			if _state_timer <= 0.0:
				attack_state = AttackState.COOLDOWN
				_state_timer = ATTACK_COOLDOWN
		AttackState.COOLDOWN:
			_state_timer = maxf(0.0, _state_timer - delta * _frost_multiplier)
			_move_around_player(toward, distance)
			if _state_timer <= 0.0:
				attack_state = AttackState.POSITIONING
		AttackState.POSITIONING:
			_state_timer = maxf(0.0, _state_timer - delta * _frost_multiplier)
			if distance >= ATTACK_RANGE_MIN and distance <= ATTACK_RANGE_MAX and _state_timer <= 0.0:
				_begin_telegraph(toward)
			else:
				_move_around_player(toward, distance)
	move_and_slide()
	_clamp_to_room(24.0)
	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if attack_state != AttackState.TELEGRAPH and attack_state != AttackState.BURST and _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")
	_update_external_sprite_feedback()
	queue_redraw()


func _move_around_player(toward: Vector2, distance: float) -> void:
	var movement_direction := Vector2.ZERO
	if distance < ATTACK_RANGE_MIN:
		movement_direction = -toward
	elif distance > ATTACK_RANGE_MAX:
		movement_direction = toward
	else:
		movement_direction = toward.orthogonal() * _strafe_sign
	velocity = _steer_around_obstacles(movement_direction) * move_speed * _frost_multiplier


func _begin_telegraph(aim_direction: Vector2) -> void:
	attack_state = AttackState.TELEGRAPH
	_state_timer = TELEGRAPH_DURATION
	locked_direction = aim_direction.normalized()
	locked_trajectory_end = _trajectory_end(global_position, locked_direction)
	velocity = Vector2.ZERO
	if is_instance_valid(_sprite):
		_sprite.flip_h = locked_direction.x < 0.0
	_visual_lock_timer = TELEGRAPH_DURATION
	_play_visual_animation("attack", true)


func _fire_locked_arrow() -> void:
	if is_elite:
		_fire_elite_arrow_burst()
		return
	_spawn_arrow(ARROW_SPEED, contact_damage)


func _fire_elite_arrow_burst() -> void:
	var elite_stat_multiplier := 3.0
	if is_instance_valid(archetype):
		elite_stat_multiplier = maxf(0.01, float(archetype.get("elite_stat_multiplier")))
	var normal_arrow_damage := contact_damage / elite_stat_multiplier
	for arrow_index in range(ELITE_ARROW_COUNT):
		if _dying or not is_instance_valid(target):
			return
		_spawn_arrow(ARROW_SPEED, normal_arrow_damage * ELITE_ARROW_DAMAGE_MULTIPLIER)
		if arrow_index < ELITE_ARROW_COUNT - 1:
			await get_tree().create_timer(ELITE_ARROW_INTERVAL / maxf(0.2, _frost_multiplier), false).timeout


func _spawn_arrow(arrow_speed: float, arrow_damage: float) -> void:
	var projectile := PROJECTILE_SCENE.instantiate() as EnemyProjectile
	get_parent().add_child(projectile)
	projectile.configure(
		EnemyProjectile.Kind.ARROW,
		global_position + locked_direction * 28.0,
		locked_direction,
		arrow_speed,
		arrow_damage,
		room_bounds,
		target,
		room_bounds.size.length() * 2.0,
		Color("#f4dfb1"),
		room_environment
	)


func _trajectory_end(origin: Vector2, direction: Vector2) -> Vector2:
	var trace_limit := room_bounds.size.length() * 2.0
	if is_instance_valid(room_environment):
		return Vector2(room_environment.raycast_environment(origin, direction, trace_limit, 7.0).position)
	var bounds := room_bounds.grow(-8.0)
	var distance_x := INF
	var distance_y := INF
	if direction.x > 0.0001:
		distance_x = (bounds.end.x - origin.x) / direction.x
	elif direction.x < -0.0001:
		distance_x = (bounds.position.x - origin.x) / direction.x
	if direction.y > 0.0001:
		distance_y = (bounds.end.y - origin.y) / direction.y
	elif direction.y < -0.0001:
		distance_y = (bounds.position.y - origin.y) / direction.y
	return origin + direction * minf(distance_x, distance_y)


func _clamp_to_room(margin: float) -> void:
	global_position.x = clampf(global_position.x, room_bounds.position.x + margin, room_bounds.end.x - margin)
	global_position.y = clampf(global_position.y, room_bounds.position.y + margin, room_bounds.end.y - margin)


func _draw() -> void:
	if attack_state == AttackState.TELEGRAPH:
		draw_line(Vector2.ZERO, to_local(locked_trajectory_end), Color(1.0, 0.32, 0.28, 0.72), 3.0, true)
		draw_string(UI_FONT, Vector2(-7.0, -47.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, Color("#ffd84f"))
	draw_ellipse(Vector2(0.0, 22.0), 22.0, 7.0, Color(0.0, 0.0, 0.0, 0.28))
	if _has_external_visual():
		_draw_health_bar(-58.0)
		return
	var bone := Color("#fff0b7") if _hit_flash > 0.0 else Color("#ddd4b8")
	draw_circle(Vector2(0.0, -10.0), 15.0, bone)
	draw_rect(Rect2(-10.0, 2.0, 20.0, 24.0), bone)
	draw_circle(Vector2(-6.0, -12.0), 3.5, Color("#25222a"))
	draw_circle(Vector2(6.0, -12.0), 3.5, Color("#25222a"))
	for rib_y in [7.0, 13.0, 19.0]:
		draw_line(Vector2(-9.0, rib_y), Vector2(9.0, rib_y), Color("#6d665b"), 2.0, true)
	draw_arc(Vector2(17.0, 4.0), 22.0, -1.2, 1.2, 24, Color("#9d6238"), 4.0, true)
	draw_line(Vector2(25.0, -16.0), Vector2(25.0, 24.0), Color("#e8d9b1"), 2.0, true)
	_draw_health_bar(-40.0)

func _draw_health_bar(y_position: float) -> void:
	if _dying:
		return
	var ratio := health / maxf(0.01, max_health)
	draw_rect(Rect2(-24.0, y_position, 48.0, 6.0), Color(0.08, 0.1, 0.14, 0.85))
	draw_rect(Rect2(-23.0, y_position + 1.0, 46.0 * ratio, 4.0), Color("#75e286"))
	if is_elite:
		_draw_elite_marker(Vector2(0.0, y_position - 13.0))
