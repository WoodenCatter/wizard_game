class_name GrayboxPlayer
extends CharacterBody2D

signal health_changed(current: float, maximum: float)
signal died

var max_health := 10.0
var health := 10.0
var move_speed := 240.0
var movement_input := Vector2.ZERO
var room_bounds := Rect2(80.0, 100.0, 1120.0, 520.0)
var attack_speed_multiplier := 1.0
var invulnerable := false
var _hit_flash := 0.0
var _dead := false
var _sprite: AnimatedSprite2D
var _animation_player: AnimationPlayer
var _visual_animation := ""
var _visual_lock_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sprite = get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	_animation_player = get_node_or_null("VisualRoot/AnimationPlayer") as AnimationPlayer
	queue_redraw()


func _physics_process(delta: float) -> void:
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	if _dead:
		velocity = Vector2.ZERO
		return

	velocity = movement_input.limit_length(1.0) * move_speed
	move_and_slide()
	global_position.x = clampf(global_position.x, room_bounds.position.x + 24.0, room_bounds.end.x - 24.0)
	global_position.y = clampf(global_position.y, room_bounds.position.y + 24.0, room_bounds.end.y - 24.0)
	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		queue_redraw()


func take_damage(amount: float) -> void:
	if _dead or invulnerable:
		return
	health = maxf(0.0, health - amount)
	_hit_flash = 0.16
	_visual_lock_timer = 0.16
	_play_visual_animation("hit", true)
	health_changed.emit(health, max_health)
	queue_redraw()
	if health <= 0.0:
		_dead = true
		_play_visual_animation("death", true)
		died.emit()


func restore_full_health() -> void:
	_dead = false
	health = max_health
	health_changed.emit(health, max_health)
	_play_visual_animation("idle", true)
	queue_redraw()


func apply_persistent_stats(new_max_health: float, new_move_speed: float, restore_health: bool) -> void:
	max_health = new_max_health
	move_speed = new_move_speed
	if restore_health:
		health = max_health
	else:
		health = minf(health, max_health)
	health_changed.emit(health, max_health)
	queue_redraw()


func set_invulnerable(active: bool) -> void:
	invulnerable = active
	queue_redraw()


func play_cast_animation() -> void:
	if _dead:
		return
	_visual_lock_timer = _animation_duration(&"cast")
	_play_visual_animation("cast", true)


func get_death_animation_duration() -> float:
	return maxf(0.1, _animation_duration(&"death"))


func get_staff_tip_global_position() -> Vector2:
	var facing_left := is_instance_valid(_sprite) and _sprite.flip_h
	return to_global(Vector2(-24.0 if facing_left else 24.0, -18.0))


func _play_visual_animation(animation_name: String, force: bool = false) -> void:
	if is_instance_valid(_sprite) and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation_name):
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
	if not is_instance_valid(_sprite) or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(animation_name):
		return 0.0
	var frame_count := _sprite.sprite_frames.get_frame_count(animation_name)
	var speed := _sprite.sprite_frames.get_animation_speed(animation_name)
	return float(frame_count) / maxf(0.01, speed * absf(_sprite.speed_scale))


func _has_external_visual() -> bool:
	return is_instance_valid(_sprite) and _sprite.sprite_frames != null and _sprite.sprite_frames.get_frame_count(_sprite.animation) > 0


func _draw() -> void:
	if _has_external_visual():
		if invulnerable:
			draw_circle(Vector2.ZERO, 38.0, Color(0.35, 0.9, 1.0, 0.16))
			draw_circle(Vector2.ZERO, 38.0, Color("#8deeff"), false, 4.0, true)
		return
	# 无素材灰盒魔法师：影子、斗篷、头部和法杖。
	draw_ellipse(Vector2(0.0, 18.0), 23.0, 9.0, Color(0.0, 0.0, 0.0, 0.32))
	var robe_color := Color("#fff4c7") if _hit_flash > 0.0 else Color("#5b7cfa")
	draw_colored_polygon(PackedVector2Array([Vector2(-20.0, 22.0), Vector2(20.0, 22.0), Vector2(12.0, -6.0), Vector2(-12.0, -6.0)]), robe_color)
	draw_circle(Vector2(0.0, -14.0), 12.0, Color("#f1c7a5"))
	draw_colored_polygon(PackedVector2Array([Vector2(-18.0, -16.0), Vector2(18.0, -16.0), Vector2(0.0, -42.0)]), Color("#7547b8"))
	draw_line(Vector2(20.0, 18.0), Vector2(30.0, -28.0), Color("#9b6a3c"), 5.0, true)
	if invulnerable:
		draw_circle(Vector2.ZERO, 38.0, Color(0.35, 0.9, 1.0, 0.16))
		draw_circle(Vector2.ZERO, 38.0, Color("#8deeff"), false, 4.0, true)
