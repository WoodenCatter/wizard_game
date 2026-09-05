class_name DarkTurretEnemy
extends GrayboxEnemy

const PROJECTILE_SCENE := preload("res://scenes/effects/enemy_projectile.tscn")
const FIRE_INTERVAL := 0.38
const ELITE_FIRE_INTERVAL := 0.24
const DIRECTION_COUNT := 8
const DIRECTION_STEP := TAU / float(DIRECTION_COUNT)
const START_ANGLE := -PI * 0.5
const REQUIRED_VISUAL_ANIMATIONS: Array[StringName] = [&"attack"]

var _direction_index := 0


func _ready() -> void:
	super._ready()
	_authored_visual_valid = _validate_authored_sprite_animations(REQUIRED_VISUAL_ANIMATIONS, "黑暗炮台")
	_show_direction_frame()


func configure(player: GrayboxPlayer, bounds: Rect2, room_number: int, elite: bool = false, config: Resource = null) -> void:
	super.configure(player, bounds, room_number, elite, config)
	# 炮台无法移动和追击，生命值略高于同层普通怪，但不再像上一版那样过厚。
	max_health *= 1.5
	health = max_health
	move_speed = 0.0
	velocity = Vector2.ZERO
	_attack_timer = 0.25


func _physics_process(delta: float) -> void:
	if _dying or not is_instance_valid(target):
		return
	_update_status_effects(delta)
	if _dying:
		return
	velocity = Vector2.ZERO
	_attack_timer = maxf(0.0, _attack_timer - delta * _frost_multiplier)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	if _attack_timer <= 0.0:
		_fire_rotating_orb()
		_attack_timer = ELITE_FIRE_INTERVAL if is_elite else FIRE_INTERVAL
	_update_external_sprite_feedback()
	queue_redraw()


func _fire_rotating_orb() -> void:
	var projectile_direction := Vector2.from_angle(START_ANGLE + DIRECTION_STEP * float(_direction_index))
	_show_direction_frame()
	_spawn_orb(projectile_direction)
	_direction_index = (_direction_index + 1) % DIRECTION_COUNT


func _spawn_orb(projectile_direction: Vector2) -> void:
	var projectile := PROJECTILE_SCENE.instantiate() as EnemyProjectile
	get_parent().add_child(projectile)
	projectile.configure(
		EnemyProjectile.Kind.ORB,
		global_position + projectile_direction * 34.0,
		projectile_direction,
		maxf(285.0, float(target.get("move_speed")) * 1.18),
		contact_damage,
		room_bounds,
		target,
		room_bounds.size.length() * 2.0,
		Color("#b36cff"),
		room_environment
	)


func _show_direction_frame() -> void:
	if not _authored_visual_valid or not is_instance_valid(_sprite):
		return
	_sprite.animation = &"attack"
	_sprite.pause()
	_sprite.frame = _direction_index


func _draw() -> void:
	draw_ellipse(Vector2(0.0, 12.0), 32.0, 10.0, Color(0.0, 0.0, 0.0, 0.32))
	if not _has_external_visual():
		var body_color := Color("#fff1a8") if _hit_flash > 0.0 else Color("#21172c")
		draw_circle(Vector2(0.0, -9.0), 29.0, body_color)
		draw_circle(Vector2(0.0, -12.0), 18.0, Color("#6e2ca3"))
		draw_circle(Vector2(0.0, -12.0), 10.0, Color("#d34cff"))
		draw_line(Vector2(0.0, -21.0), Vector2(0.0, -3.0), Color("#160d20"), 5.0, true)
		var direction := Vector2.from_angle(START_ANGLE + DIRECTION_STEP * float(_direction_index))
		draw_circle(direction * 31.0 + Vector2(0.0, -9.0), 6.0, Color("#d34cff"))
	if not _dying:
		var ratio := health / maxf(0.01, max_health)
		draw_rect(Rect2(-27.0, -68.0, 54.0, 6.0), Color(0.08, 0.1, 0.14, 0.85))
		draw_rect(Rect2(-26.0, -67.0, 52.0 * ratio, 4.0), Color("#75e286"))
		if is_elite:
			_draw_elite_marker(Vector2(0.0, -81.0), 10.0)
