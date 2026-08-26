class_name RoomPortal
extends Node2D

const VISUAL_TEXTURE := preload("res://assets/effects/portal/room_portal_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")
const UI_FONT := preload("res://assets/fonts/MaShanZheng/MaShanZheng-Regular.ttf")

var destination_label := "进入下一关"
var interaction_distance := 104.0
var _elapsed := 0.0
var _activating := false
var _elite_variant := false
var _sprite: AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1
	add_to_group("room_portals")
	_sprite = get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if is_instance_valid(_sprite):
		_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(VISUAL_TEXTURE, [
			{"name": &"idle", "speed": 5.5, "loop": true},
			{"name": &"activate", "speed": 9.0, "loop": false},
		])
		_sprite.play(&"idle")
	queue_redraw()


func configure(label_text: String, elite_variant: bool = false) -> void:
	destination_label = label_text
	_elite_variant = elite_variant
	if is_instance_valid(_sprite):
		_sprite.modulate = Color(0.34, 0.35, 0.40, 1.0) if _elite_variant else Color.WHITE
	queue_redraw()


func is_near_player(player: Node2D) -> bool:
	return not _activating and is_instance_valid(player) and player.global_position.distance_to(global_position) <= interaction_distance


func begin_activation() -> float:
	if _activating:
		return 0.0
	_activating = true
	if is_instance_valid(_sprite) and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"activate"):
		_sprite.play(&"activate")
		queue_redraw()
		var frame_count := _sprite.sprite_frames.get_frame_count(&"activate")
		var speed := _sprite.sprite_frames.get_animation_speed(&"activate")
		return float(frame_count) / maxf(0.01, speed * absf(_sprite.speed_scale))
	return 0.28


func is_activating() -> bool:
	return _activating


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_elapsed * 2.2)
	draw_ellipse(Vector2(0.0, 44.0), 55.0, 16.0, Color(0.0, 0.0, 0.0, 0.30))
	if not is_instance_valid(_sprite) or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(&"idle"):
		var aura_color := Color(0.16, 0.16, 0.20, 0.10 + pulse * 0.04) if _elite_variant else Color(0.08, 0.58, 1.0, 0.08 + pulse * 0.04)
		draw_circle(Vector2.ZERO, 58.0 + pulse * 4.0, aura_color)
		for ring_index in range(4):
			var phase := _elapsed * (1.15 + float(ring_index) * 0.13) + float(ring_index) * 1.4
			var radius_x := 22.0 + float(ring_index) * 9.0
			var radius_y := 48.0 - float(ring_index) * 5.0
			var points := PackedVector2Array()
			for point_index in range(33):
				var angle := TAU * float(point_index) / 32.0 + phase
				points.append(Vector2(cos(angle) * radius_x, sin(angle) * radius_y))
			var ring_color := Color(0.32 + ring_index * 0.04, 0.33 + ring_index * 0.04, 0.39 + ring_index * 0.04, 0.82 - ring_index * 0.12) if _elite_variant else Color(0.18 + ring_index * 0.08, 0.72, 1.0, 0.82 - ring_index * 0.12)
			draw_polyline(points, ring_color, 4.0, true)
		draw_circle(Vector2.ZERO, 22.0, Color("#08080d") if _elite_variant else Color("#07152f"))
		draw_circle(Vector2(-7.0, -10.0), 6.0, Color(0.64, 0.65, 0.72, 0.64) if _elite_variant else Color(0.72, 0.94, 1.0, 0.72))
	var shown_label := "传送中……" if _activating else destination_label
	var label_color := Color("#d0d0da") if _elite_variant else Color("#e0f8ff" if _activating else "#b8efff")
	draw_string(UI_FONT, Vector2(-64.0, 82.0), shown_label, HORIZONTAL_ALIGNMENT_CENTER, 128.0, 18, label_color)
