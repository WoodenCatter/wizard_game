class_name WeaponFamiliar
extends Node2D

const VISUAL_TEXTURE := preload("res://assets/effects/weapons/familiar_orb_sheet.png")
const SHEET_BUILDER := preload("res://scripts/utils/sprite_sheet_animation_builder.gd")

var rarity_color := Color("#54a8ff")
var _sprite: AnimatedSprite2D
var _consumed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = SHEET_BUILDER.build_from_rows(VISUAL_TEXTURE, [
		{"name": &"idle", "speed": 8.0, "loop": true},
		{"name": &"attack", "speed": 13.0, "loop": false},
	], 6)
	_sprite.scale = Vector2.ONE * 0.14
	_sprite.play(&"idle")
	add_child(_sprite)
	_apply_rarity_tint()
	queue_redraw()


func configure(color: Color) -> void:
	rarity_color = color
	_apply_rarity_tint()
	queue_redraw()


func is_available() -> bool:
	return not _consumed and not is_queued_for_deletion()


func play_attack() -> void:
	if _consumed or not is_instance_valid(_sprite):
		return
	_sprite.play(&"attack")
	await get_tree().create_timer(0.46, false).timeout
	if is_instance_valid(_sprite) and not _consumed:
		_sprite.play(&"idle")


func consume() -> void:
	if _consumed:
		return
	_consumed = true
	if is_instance_valid(_sprite):
		_sprite.play(&"attack")
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ONE * 1.5, 0.34)
	tween.tween_property(self, "modulate:a", 0.0, 0.34)
	await tween.finished
	if is_instance_valid(self):
		queue_free()


func _apply_rarity_tint() -> void:
	if is_instance_valid(_sprite):
		_sprite.modulate = Color.WHITE.lerp(rarity_color, 0.16)


func _draw() -> void:
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, Color(rarity_color, 0.42), 1.5, true)
