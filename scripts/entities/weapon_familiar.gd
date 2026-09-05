class_name WeaponFamiliar
extends Node2D

const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const REQUIRED_ANIMATIONS: Array[StringName] = [&"idle", &"attack"]

var rarity_color := Color("#54a8ff")
var _consumed := false
var _authored_visual_valid := false

@onready var _sprite: AnimatedSprite2D = $VisualRoot/AnimatedSprite2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	_authored_visual_valid = ANIMATION_VALIDATOR.require_animations(
		_sprite,
		REQUIRED_ANIMATIONS,
		"星灵法杖光球"
	)
	if is_instance_valid(_sprite):
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.scale = Vector2.ONE * 0.14
	if _authored_visual_valid:
		_sprite.play(&"idle")
	_apply_rarity_tint()
	queue_redraw()


func configure(color: Color) -> void:
	rarity_color = color
	_apply_rarity_tint()
	queue_redraw()


func is_available() -> bool:
	return not _consumed and not is_queued_for_deletion()


func play_attack() -> void:
	if _consumed or not _authored_visual_valid:
		return
	_sprite.play(&"attack")
	await get_tree().create_timer(0.46, false).timeout
	if _authored_visual_valid and is_instance_valid(_sprite) and not _consumed:
		_sprite.play(&"idle")


func consume() -> void:
	if _consumed:
		return
	_consumed = true
	if _authored_visual_valid:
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
	if not _authored_visual_valid:
		draw_circle(Vector2.ZERO, 10.0, Color(rarity_color, 0.72))
		draw_circle(Vector2.ZERO, 5.0, Color("#fffbd1"))
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, Color(rarity_color, 0.42), 1.5, true)
