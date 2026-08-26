class_name DarkMageEnemy
extends GrayboxEnemy

const PROJECTILE_SCENE := preload("res://scenes/effects/enemy_projectile.tscn")
const VISUAL_TEXTURE := preload("res://assets/enemies/animated/dark_mage_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")
const ATTACK_RANGE := 440.0
const COMFORT_MIN := 215.0
const COMFORT_MAX := 335.0
const ATTACK_INTERVAL := 2.35
const SPREAD_ANGLE := 14.0
const ELITE_RING_PROJECTILE_COUNT := 12

var _strafe_sign := 1.0
var _strafe_change_timer := 1.6
var _cast_flash := 0.0


func _ready() -> void:
	super._ready()
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(VISUAL_TEXTURE, [
		{"name": &"idle", "speed": 5.0, "loop": true},
		{"name": &"walk", "speed": 8.0, "loop": true},
		{"name": &"attack", "speed": 9.0, "loop": false},
		{"name": &"death", "speed": 7.0, "loop": false},
	])
	_play_visual_animation("idle", true)


func configure(player: GrayboxPlayer, bounds: Rect2, room_number: int, elite: bool = false, config: Resource = null) -> void:
	super.configure(player, bounds, room_number, elite, config)
	move_speed = 96.0
	_attack_timer = 0.75


func _physics_process(delta: float) -> void:
	if _dying or not is_instance_valid(target):
		return
	_update_status_effects(delta)
	if _dying:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta * _frost_multiplier)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	_cast_flash = maxf(0.0, _cast_flash - delta)
	_strafe_change_timer -= delta * _frost_multiplier
	if _strafe_change_timer <= 0.0:
		_strafe_change_timer = randf_range(1.4, 2.3)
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
		movement_direction += toward * clampf((distance - 275.0) / 180.0, -0.35, 0.35)
	velocity = _steer_around_obstacles(movement_direction) * move_speed * _frost_multiplier
	move_and_slide()
	_clamp_to_room(24.0)
	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if _attack_timer <= 0.0 and distance <= ATTACK_RANGE:
		if is_instance_valid(_sprite):
			_sprite.flip_h = toward.x < 0.0
		_fire_scatter(toward)
		_attack_timer = ATTACK_INTERVAL
		_cast_flash = 0.28
		_visual_lock_timer = maxf(_visual_lock_timer, _animation_duration(&"attack"))
		_play_visual_animation("attack", true)
	elif _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")
	_update_external_sprite_feedback()
	queue_redraw()


func _fire_scatter(aim_direction: Vector2) -> void:
	var base_angle := aim_direction.angle()
	if is_elite:
		for projectile_index in range(ELITE_RING_PROJECTILE_COUNT):
			var projectile_direction := Vector2.from_angle(base_angle + TAU * float(projectile_index) / float(ELITE_RING_PROJECTILE_COUNT))
			_spawn_orb(projectile_direction)
		return
	for offset_index in [-1, 0, 1]:
		var projectile_direction := Vector2.from_angle(base_angle + deg_to_rad(SPREAD_ANGLE * float(offset_index)))
		_spawn_orb(projectile_direction)


func _spawn_orb(projectile_direction: Vector2) -> void:
	var projectile := PROJECTILE_SCENE.instantiate() as EnemyProjectile
	get_parent().add_child(projectile)
	projectile.configure(
		EnemyProjectile.Kind.ORB,
		global_position + projectile_direction * 28.0,
		projectile_direction,
		float(target.get("move_speed")) * 1.18,
		contact_damage,
		room_bounds,
		target,
		room_bounds.size.length() * 2.0,
		Color("#b36cff"),
		room_environment
	)


func _clamp_to_room(margin: float) -> void:
	global_position.x = clampf(global_position.x, room_bounds.position.x + margin, room_bounds.end.x - margin)
	global_position.y = clampf(global_position.y, room_bounds.position.y + margin, room_bounds.end.y - margin)


func _draw() -> void:
	draw_ellipse(Vector2(0.0, 21.0), 23.0, 8.0, Color(0.0, 0.0, 0.0, 0.28))
	if _has_external_visual():
		_draw_health_bar(-58.0)
		return
	var robe_color := Color("#fff1a8") if _hit_flash > 0.0 else Color("#302040")
	draw_colored_polygon(PackedVector2Array([
		Vector2(-20.0, 24.0), Vector2(20.0, 24.0), Vector2(13.0, -9.0), Vector2(-13.0, -9.0),
	]), robe_color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-17.0, -9.0), Vector2(17.0, -9.0), Vector2(0.0, -34.0),
	]), Color("#15111d"))
	draw_circle(Vector2(-6.0, -9.0), 2.5, Color("#d796ff"))
	draw_circle(Vector2(6.0, -9.0), 2.5, Color("#d796ff"))
	draw_line(Vector2(17.0, 19.0), Vector2(28.0, -25.0), Color("#684a36"), 4.0, true)
	draw_circle(Vector2(29.0, -28.0), 7.0, Color("#9a53e7"))
	if _cast_flash > 0.0:
		draw_circle(Vector2(29.0, -28.0), 15.0, Color(0.72, 0.35, 1.0, _cast_flash * 0.8))
	_draw_health_bar(-42.0)

func _draw_health_bar(y_position: float) -> void:
	if _dying:
		return
	var ratio := health / maxf(0.01, max_health)
	draw_rect(Rect2(-24.0, y_position, 48.0, 6.0), Color(0.08, 0.1, 0.14, 0.85))
	draw_rect(Rect2(-23.0, y_position + 1.0, 46.0 * ratio, 4.0), Color("#75e286"))
	if is_elite:
		_draw_elite_marker(Vector2(0.0, y_position - 13.0))
