class_name MagmaEnemy
extends GrayboxEnemy

enum AttackState { CHASE, TELEGRAPH, COOLDOWN }

const TRIGGER_DISTANCE := 112.0
const TELEGRAPH_DURATION := 1.0
const ATTACK_COOLDOWN := 2.45
const SLAM_RADIUS := 108.0
const VISUAL_TEXTURE := preload("res://assets/enemies/animated/magma_monster_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")
const SLAM_EFFECT_SCENE := preload("res://scenes/effects/magma_slam_effect.tscn")
const ELITE_LAVA_PUDDLE_SCENE := preload("res://scenes/effects/elite_lava_puddle.tscn")
const ELITE_LAVA_RADIUS := 62.0
const ELITE_LAVA_DURATION := 6.0
const BASE_DAMAGE_MULTIPLIER := 2.0

var attack_state := AttackState.CHASE
var _state_timer := 0.0
var _orbit_phase := 0.0
var _jump_progress := 0.0
var _impact_visual_timer := 0.0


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
	# 跳砸有1秒预警，基础伤害设为同层血怪近战伤害的2倍。
	contact_damage *= BASE_DAMAGE_MULTIPLIER
	move_speed = 112.0
	attack_state = AttackState.CHASE
	_state_timer = 0.0


func _physics_process(delta: float) -> void:
	if _dying or not is_instance_valid(target):
		return
	_update_status_effects(delta)
	if _dying:
		return
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	_impact_visual_timer = maxf(0.0, _impact_visual_timer - delta)
	var offset := target.global_position - global_position
	var distance := offset.length()
	var toward := offset.normalized() if distance > 0.01 else Vector2.RIGHT
	match attack_state:
		AttackState.TELEGRAPH:
			velocity = Vector2.ZERO
			_state_timer = maxf(0.0, _state_timer - delta * _frost_multiplier)
			_jump_progress = 1.0 - _state_timer / TELEGRAPH_DURATION
			if _state_timer <= 0.0:
				_resolve_slam()
				attack_state = AttackState.COOLDOWN
				_state_timer = ATTACK_COOLDOWN
				_jump_progress = 0.0
		AttackState.COOLDOWN:
			_state_timer = maxf(0.0, _state_timer - delta * _frost_multiplier)
			_orbit_phase += delta * 1.4 * _frost_multiplier
			var orbit_target := target.global_position + Vector2.from_angle(_orbit_phase) * 185.0
			velocity = _steer_around_obstacles(orbit_target - global_position) * move_speed * 0.72 * _frost_multiplier
			if _state_timer <= 0.0:
				attack_state = AttackState.CHASE
		AttackState.CHASE:
			if distance <= TRIGGER_DISTANCE:
				attack_state = AttackState.TELEGRAPH
				_state_timer = TELEGRAPH_DURATION
				_jump_progress = 0.0
				velocity = Vector2.ZERO
				if is_instance_valid(_sprite):
					_sprite.flip_h = toward.x < 0.0
				_visual_lock_timer = TELEGRAPH_DURATION
				_play_visual_animation("attack", true)
			else:
				velocity = _steer_around_obstacles(toward) * move_speed * 1.22 * _frost_multiplier
	move_and_slide()
	_clamp_to_room(25.0)
	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if attack_state != AttackState.TELEGRAPH and _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")
	_update_external_sprite_feedback()
	queue_redraw()


func _resolve_slam() -> void:
	_impact_visual_timer = 0.34
	var effect := SLAM_EFFECT_SCENE.instantiate() as MagmaSlamEffect
	get_parent().add_child(effect)
	effect.global_position = global_position
	effect.configure(SLAM_RADIUS)
	if is_instance_valid(target) and target.global_position.distance_to(global_position) <= SLAM_RADIUS:
		target.take_damage(contact_damage)
	if is_elite:
		var puddle := ELITE_LAVA_PUDDLE_SCENE.instantiate() as EliteLavaPuddle
		get_parent().add_child(puddle)
		puddle.configure(
			global_position,
			ELITE_LAVA_RADIUS,
			ELITE_LAVA_DURATION,
			maxf(0.5, contact_damage * 0.25),
			target
		)


func _clamp_to_room(margin: float) -> void:
	global_position.x = clampf(global_position.x, room_bounds.position.x + margin, room_bounds.end.x - margin)
	global_position.y = clampf(global_position.y, room_bounds.position.y + margin, room_bounds.end.y - margin)


func _draw() -> void:
	var has_external_visual := _has_external_visual()
	if attack_state == AttackState.TELEGRAPH:
		draw_circle(Vector2.ZERO, SLAM_RADIUS, Color(1.0, 0.24, 0.06, 0.09))
		draw_arc(Vector2.ZERO, SLAM_RADIUS, 0.0, TAU, 64, Color("#ff6542"), 4.0, true)
		draw_string(UI_FONT, Vector2(-7.0, -51.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, Color("#ffd84f"))
	if _impact_visual_timer > 0.0 and not has_external_visual:
		var impact_alpha := _impact_visual_timer / 0.34
		draw_circle(Vector2.ZERO, SLAM_RADIUS, Color(1.0, 0.42, 0.08, 0.28 * impact_alpha))
		draw_arc(Vector2.ZERO, SLAM_RADIUS, 0.0, TAU, 64, Color(1.0, 0.9, 0.38, impact_alpha), 7.0, true)
	var body_offset := Vector2.ZERO if has_external_visual else Vector2(0.0, -sin(_jump_progress * PI) * 20.0)
	draw_ellipse(Vector2(0.0, 23.0), 25.0, 8.0, Color(0.0, 0.0, 0.0, 0.28))
	if has_external_visual:
		_draw_health_bar(-60.0)
		return
	var rock_color := Color("#fff0a0") if _hit_flash > 0.0 else Color("#4b302b")
	draw_circle(body_offset + Vector2(0.0, 6.0), 25.0, rock_color)
	draw_colored_polygon(PackedVector2Array([
		body_offset + Vector2(-21.0, 3.0), body_offset + Vector2(-8.0, -22.0),
		body_offset + Vector2(13.0, -19.0), body_offset + Vector2(24.0, 8.0),
		body_offset + Vector2(7.0, 26.0), body_offset + Vector2(-17.0, 21.0),
	]), rock_color)
	draw_line(body_offset + Vector2(-11.0, -15.0), body_offset + Vector2(-3.0, 2.0), Color("#ff6b2e"), 4.0, true)
	draw_line(body_offset + Vector2(-3.0, 2.0), body_offset + Vector2(8.0, 18.0), Color("#ffb12e"), 4.0, true)
	draw_line(body_offset + Vector2(14.0, -11.0), body_offset + Vector2(5.0, 2.0), Color("#ff6b2e"), 3.0, true)
	draw_circle(body_offset + Vector2(-8.0, -4.0), 3.0, Color("#ffd34e"))
	draw_circle(body_offset + Vector2(8.0, -4.0), 3.0, Color("#ffd34e"))
	_draw_health_bar(-43.0)

func _draw_health_bar(y_position: float) -> void:
	if _dying:
		return
	var ratio := health / maxf(0.01, max_health)
	draw_rect(Rect2(-24.0, y_position, 48.0, 6.0), Color(0.08, 0.1, 0.14, 0.85))
	draw_rect(Rect2(-23.0, y_position + 1.0, 46.0 * ratio, 4.0), Color("#75e286"))
	if is_elite:
		_draw_elite_marker(Vector2(0.0, y_position - 13.0))
