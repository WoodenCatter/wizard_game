class_name GrayboxEnemy
extends CharacterBody2D

signal defeated(enemy: GrayboxEnemy, drop_position: Vector2)
signal damaged(enemy: GrayboxEnemy, amount: float, is_critical: bool, hit_position: Vector2)

var target: GrayboxPlayer
var room_bounds := Rect2()
var max_health := 15.0
var health := 15.0
var contact_damage := 1.0
var move_speed := 82.0
var is_elite := false
var _attack_distance := 31.0
var _attack_timer := 0.0
var _hit_flash := 0.0
var _dying := false
var archetype: Resource
var _sprite: AnimatedSprite2D
var _animation_player: AnimationPlayer
var _visual_animation := ""
var _visual_lock_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sprite = get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	_animation_player = get_node_or_null("VisualRoot/AnimationPlayer") as AnimationPlayer
	add_to_group("room_enemies")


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
		_attack_distance = 41.0
		var elite_scale := 1.28 if not is_instance_valid(archetype) else float(archetype.get("elite_visual_scale"))
		scale = Vector2.ONE * elite_scale
	health = max_health


func _physics_process(delta: float) -> void:
	if _dying or not is_instance_valid(target):
		return

	_attack_timer = maxf(0.0, _attack_timer - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_visual_lock_timer = maxf(0.0, _visual_lock_timer - delta)
	var offset := target.global_position - global_position
	if offset.length() > _attack_distance:
		velocity = offset.normalized() * move_speed
		move_and_slide()
		global_position.x = clampf(global_position.x, room_bounds.position.x + 20.0, room_bounds.end.x - 20.0)
		global_position.y = clampf(global_position.y, room_bounds.position.y + 20.0, room_bounds.end.y - 20.0)
	else:
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			target.take_damage(contact_damage)
			_attack_timer = 1.0
	if is_instance_valid(_sprite) and velocity.length() > 1.0:
		_sprite.flip_h = velocity.x < 0.0
	if _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")
	queue_redraw()


func take_damage(amount: float, is_critical: bool = false) -> void:
	if _dying:
		return
	var number_offset := -38.0 if is_elite else -27.0
	damaged.emit(self, amount, is_critical, global_position + Vector2(0.0, number_offset))
	health = maxf(0.0, health - amount)
	_hit_flash = 0.12
	_visual_lock_timer = 0.12
	_play_visual_animation("hit", true)
	queue_redraw()
	if health <= 0.0:
		_dying = true
		velocity = Vector2.ZERO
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


func _draw() -> void:
	var normal_color := Color("#9259df") if is_elite else Color("#df5266")
	var body_color := Color("#fff0aa") if _hit_flash > 0.0 else normal_color
	var has_external_visual := is_instance_valid(_sprite) and _sprite.sprite_frames != null and _sprite.sprite_frames.get_frame_count(_sprite.animation) > 0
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
		draw_rect(Rect2(-24.0, -34.0, 48.0, 6.0), Color(0.08, 0.1, 0.14, 0.85))
		draw_rect(Rect2(-23.0, -33.0, 46.0 * ratio, 4.0), Color("#75e286"))
		if is_elite:
			draw_string(ThemeDB.fallback_font, Vector2(-19.0, -42.0), "精英", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color("#f0c4ff"))
