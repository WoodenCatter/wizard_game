class_name GrayboxPlayer
extends CharacterBody2D

const WIZARD_BODY_SHEET := preload("res://assets/characters/mage/wizard_body_sheet_v3.png")
const WIZARD_CAST_SHEET := preload("res://assets/characters/mage/wizard_cast_sheet_v4.png")
const BUFF_RING_SHEET := preload("res://assets/effects/player_buff_rings.png")
const BODY_COLUMN_COUNT := 4
const CAST_COLUMN_COUNT := 8
const BODY_SPRITE_SCALE := 0.30
const STAFF_DISPLAY_HEIGHT := 86.0
const STAFF_TIP_RATIO := 0.47
const FRENZY_RING_CELL := Rect2(0.0, 0.0, 887.0, 887.0)
const BLOODLUST_RING_CELL := Rect2(887.0, 0.0, 887.0, 887.0)

# 坐标都以Player根节点为基准。新角色面向右侧，右手握点在每帧都单独校准；
# 左向时对X坐标和法杖角度镜像，角色身体与法杖始终同步。
const STAFF_HAND_ANCHORS := {
	&"idle": [Vector2(19.5, -25.0), Vector2(19.5, -25.0), Vector2(19.5, -25.0), Vector2(19.5, -25.0)],
	&"walk": [Vector2(19.5, -25.0), Vector2(19.5, -25.0), Vector2(19.5, -25.0), Vector2(19.5, -25.0)],
	&"cast": [
		Vector2(19.5, -25.0),
		Vector2(6.0, -30.0),
		Vector2(-17.5, -47.0),
		Vector2(-17.0, -60.0),
		Vector2(-9.5, -79.0),
		Vector2(-13.5, -74.0),
		Vector2(-3.0, -43.0),
		Vector2(19.5, -25.0),
	],
	&"hit": [Vector2(19.5, -25.0)],
	&"death": [Vector2(15.0, -24.0), Vector2(8.0, -12.0), Vector2(14.0, -9.0), Vector2(16.0, -8.0)],
}
const STAFF_FRAME_ROTATIONS := {
	&"idle": [0.04, 0.04, 0.04, 0.04],
	&"walk": [0.04, 0.04, 0.04, 0.04],
	&"cast": [0.04, 0.02, -0.02, -0.01, 0.0, 0.0, 0.02, 0.04],
	&"hit": [0.04],
	&"death": [0.28, 1.08, 1.48, 1.57],
}

signal health_changed(current: float, maximum: float)
signal temporary_health_changed(current: float, maximum: float)
signal temporary_health_depleted
signal died

var max_health := 10.0
var health := 10.0
var temporary_health := 0.0
var temporary_health_max := 0.0
var move_speed := 240.0
var movement_input := Vector2.ZERO
var room_bounds := Rect2(80.0, 100.0, 1120.0, 520.0)
var attack_speed_multiplier := 1.0
var invulnerable := false
var damage_guard := Callable()
var _hit_flash := 0.0
var _dead := false
var _sprite: AnimatedSprite2D
var _animation_player: AnimationPlayer
var _weapon_sprite: Sprite2D
var _frenzy_ring: Sprite2D
var _bloodlust_ring: Sprite2D
var _visual_animation := ""
var _visual_lock_timer := 0.0
var _frenzy_visible := false
var _bloodlust_visible := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_sprite = get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	_animation_player = get_node_or_null("VisualRoot/AnimationPlayer") as AnimationPlayer
	_weapon_sprite = get_node_or_null("WeaponVisual") as Sprite2D
	_frenzy_ring = get_node_or_null("BuffVisuals/FrenzyRing") as Sprite2D
	_bloodlust_ring = get_node_or_null("BuffVisuals/BloodlustRing") as Sprite2D
	_configure_body_animations()
	_configure_buff_visuals()
	if is_instance_valid(_sprite):
		_sprite.frame_changed.connect(_update_weapon_attachment)
		_sprite.animation_changed.connect(_update_weapon_attachment)
	_update_weapon_attachment()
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
		_update_weapon_attachment()
	if _visual_lock_timer <= 0.0:
		_play_visual_animation("walk" if velocity.length() > 1.0 else "idle")

	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		queue_redraw()
	if is_instance_valid(_sprite):
		_sprite.modulate = Color("#ff7777") if _hit_flash > 0.0 else Color.WHITE


func take_damage(amount: float) -> void:
	if _dead or invulnerable:
		return
	if damage_guard.is_valid() and bool(damage_guard.call(amount)):
		return
	var remaining_damage := maxf(0.0, amount)
	if temporary_health > 0.0:
		var absorbed := minf(temporary_health, remaining_damage)
		temporary_health -= absorbed
		remaining_damage -= absorbed
		temporary_health_changed.emit(temporary_health, temporary_health_max)
		if temporary_health <= 0.0:
			temporary_health = 0.0
			temporary_health_max = 0.0
			temporary_health_depleted.emit()
	if remaining_damage > 0.0:
		health = maxf(0.0, health - remaining_damage)
	_hit_flash = 0.16
	_visual_lock_timer = 0.16
	_play_visual_animation("hit", true)
	health_changed.emit(health, max_health)
	queue_redraw()
	if health <= 0.0:
		_dead = true
		_set_buff_nodes_visible(false, false)
		_play_visual_animation("death", true)
		died.emit()


func set_damage_guard(callback: Callable) -> void:
	damage_guard = callback


func restore_full_health() -> void:
	_dead = false
	_hit_flash = 0.0
	health = max_health
	clear_temporary_health()
	if is_instance_valid(_sprite):
		_sprite.modulate = Color.WHITE
	health_changed.emit(health, max_health)
	_play_visual_animation("idle", true)
	queue_redraw()


func heal(amount: float) -> float:
	if _dead or amount <= 0.0 or health >= max_health:
		return 0.0
	var previous_health := health
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)
	queue_redraw()
	return health - previous_health


func set_temporary_health(amount: float) -> void:
	temporary_health_max = maxf(0.0, amount)
	temporary_health = temporary_health_max
	temporary_health_changed.emit(temporary_health, temporary_health_max)
	queue_redraw()


func clear_temporary_health() -> void:
	if temporary_health <= 0.0 and temporary_health_max <= 0.0:
		return
	temporary_health = 0.0
	temporary_health_max = 0.0
	temporary_health_changed.emit(temporary_health, temporary_health_max)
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


func set_weapon_texture_path(texture_path: String) -> void:
	if not is_instance_valid(_weapon_sprite):
		return
	var loaded_texture := load(texture_path) as Texture2D if not texture_path.is_empty() else null
	_weapon_sprite.texture = loaded_texture
	_weapon_sprite.visible = loaded_texture != null
	if loaded_texture != null:
		var scale_factor := STAFF_DISPLAY_HEIGHT / maxf(1.0, loaded_texture.get_height())
		_weapon_sprite.scale = Vector2.ONE * scale_factor
	_update_weapon_attachment()


func set_buff_visuals(frenzy_active: bool, bloodlust_active: bool) -> void:
	_frenzy_visible = frenzy_active
	_bloodlust_visible = bloodlust_active
	_set_buff_nodes_visible(frenzy_active and not _dead, bloodlust_active and not _dead)


func get_death_animation_duration() -> float:
	return maxf(0.1, _animation_duration(&"death"))


func get_staff_tip_global_position() -> Vector2:
	if is_instance_valid(_weapon_sprite) and _weapon_sprite.visible and _weapon_sprite.texture != null:
		return _weapon_sprite.to_global(Vector2(0.0, -_weapon_sprite.texture.get_height() * STAFF_TIP_RATIO))
	var facing_left := is_instance_valid(_sprite) and _sprite.flip_h
	return to_global(Vector2(-24.0 if facing_left else 24.0, -18.0))


func _configure_body_animations() -> void:
	if not is_instance_valid(_sprite):
		return
	_sprite.scale = Vector2.ONE * BODY_SPRITE_SCALE
	_sprite.position = Vector2(0.0, -42.0)
	var body_frames := SpriteSheetAnimationBuilder.build_from_rows(WIZARD_BODY_SHEET, [
		{"name": &"idle", "speed": 3.5, "loop": true},
		{"name": &"walk", "speed": 7.0, "loop": true},
		{"name": &"cast", "speed": 10.0, "loop": false},
		{"name": &"death", "speed": 5.0, "loop": false},
	], BODY_COLUMN_COUNT)
	# 待机、行走和死亡共用4×4身体图集；施法改用独立8帧条带，
	# 既增加过渡帧，也避免为了施法帧数而复制其余动作。
	body_frames.remove_animation(&"cast")
	body_frames.add_animation(&"cast")
	body_frames.set_animation_speed(&"cast", 10.0)
	body_frames.set_animation_loop(&"cast", false)
	var cast_cell_size := WIZARD_CAST_SHEET.get_size() / Vector2(float(CAST_COLUMN_COUNT), 1.0)
	for column_index in range(CAST_COLUMN_COUNT):
		var cast_frame := AtlasTexture.new()
		cast_frame.atlas = WIZARD_CAST_SHEET
		cast_frame.region = Rect2(Vector2(float(column_index) * cast_cell_size.x, 0.0), cast_cell_size)
		body_frames.add_frame(&"cast", cast_frame)
	_sprite.sprite_frames = body_frames
	_sprite.sprite_frames.add_animation(&"hit")
	_sprite.sprite_frames.set_animation_speed(&"hit", 1.0)
	_sprite.sprite_frames.set_animation_loop(&"hit", false)
	_sprite.sprite_frames.add_frame(&"hit", _sprite.sprite_frames.get_frame_texture(&"idle", 0))
	_sprite.play(&"idle")
	_visual_animation = "idle"


func _configure_buff_visuals() -> void:
	if is_instance_valid(_frenzy_ring):
		var frenzy_texture := AtlasTexture.new()
		frenzy_texture.atlas = BUFF_RING_SHEET
		frenzy_texture.region = FRENZY_RING_CELL
		_frenzy_ring.texture = frenzy_texture
		_frenzy_ring.scale = Vector2.ONE * 0.095
	if is_instance_valid(_bloodlust_ring):
		var bloodlust_texture := AtlasTexture.new()
		bloodlust_texture.atlas = BUFF_RING_SHEET
		bloodlust_texture.region = BLOODLUST_RING_CELL
		_bloodlust_ring.texture = bloodlust_texture
		_bloodlust_ring.scale = Vector2.ONE * 0.145
	_set_buff_nodes_visible(false, false)


func _set_buff_nodes_visible(frenzy_active: bool, bloodlust_active: bool) -> void:
	if is_instance_valid(_frenzy_ring):
		_frenzy_ring.visible = frenzy_active
	if is_instance_valid(_bloodlust_ring):
		_bloodlust_ring.visible = bloodlust_active


func _update_weapon_attachment() -> void:
	if not is_instance_valid(_weapon_sprite) or not is_instance_valid(_sprite):
		return
	var animation := _sprite.animation
	var anchors: Array = STAFF_HAND_ANCHORS.get(animation, STAFF_HAND_ANCHORS[&"idle"])
	var rotations: Array = STAFF_FRAME_ROTATIONS.get(animation, STAFF_FRAME_ROTATIONS[&"idle"])
	var frame_index := clampi(_sprite.frame, 0, anchors.size() - 1)
	var anchor: Vector2 = anchors[frame_index]
	var frame_rotation := float(rotations[clampi(frame_index, 0, rotations.size() - 1)])
	if _sprite.flip_h:
		anchor.x = -anchor.x
		frame_rotation = -frame_rotation
	_weapon_sprite.position = anchor
	_weapon_sprite.rotation = frame_rotation
	_weapon_sprite.flip_h = _sprite.flip_h


func _play_visual_animation(animation_name: String, force: bool = false) -> void:
	if is_instance_valid(_sprite) and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation_name):
		if force or _visual_animation != animation_name:
			_visual_animation = animation_name
			_sprite.play(StringName(animation_name))
			_update_weapon_attachment()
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
		_draw_temporary_health()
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
	_draw_temporary_health()


func _draw_temporary_health() -> void:
	if temporary_health <= 0.0 or temporary_health_max <= 0.0:
		return
	var ratio := temporary_health / temporary_health_max
	draw_circle(Vector2.ZERO, 43.0, Color(0.72, 0.78, 0.88, 0.10))
	draw_arc(Vector2.ZERO, 43.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, Color("#d5deec"), 5.0, true)
	draw_rect(Rect2(-28.0, -54.0, 56.0, 6.0), Color(0.08, 0.1, 0.14, 0.88))
	draw_rect(Rect2(-27.0, -53.0, 54.0 * ratio, 4.0), Color("#d9e1ed"))
