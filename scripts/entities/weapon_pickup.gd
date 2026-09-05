class_name WeaponPickup
extends Node2D

const STAFF_TEXTURE := preload("res://assets/weapons/generic_staff.png")
const UI_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")
const DISPLAY_HEIGHT := 86.0

var weapon: Dictionary = {}
var target: GrayboxPlayer
var can_swap := false
var interaction_distance := 92.0
var _sprite: Sprite2D
var _name_label: Label
var _hint_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 3
	_sprite = Sprite2D.new()
	_sprite.texture = _cropped_texture(STAFF_TEXTURE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * (DISPLAY_HEIGHT / maxf(_sprite.texture.get_width(), _sprite.texture.get_height()))
	_sprite.rotation = PI * 0.5
	_sprite.position = Vector2(0.0, 12.0)
	add_child(_sprite)

	_name_label = Label.new()
	_name_label.position = Vector2(-105.0, -78.0)
	_name_label.size = Vector2(210.0, 30.0)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_size_override("font_size", 20)
	_name_label.add_theme_font_override("font", UI_FONT)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)

	_hint_label = Label.new()
	_hint_label.position = Vector2(-120.0, 50.0)
	_hint_label.size = Vector2(240.0, 28.0)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 16)
	_hint_label.add_theme_font_override("font", UI_FONT)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_label)
	_refresh_visual()


func configure(new_weapon: Dictionary, new_target: GrayboxPlayer) -> void:
	weapon = new_weapon.duplicate(true)
	target = new_target
	if is_node_ready():
		_refresh_visual()


func set_weapon(new_weapon: Dictionary) -> void:
	weapon = new_weapon.duplicate(true)
	_refresh_visual()


func is_near_player() -> bool:
	return is_instance_valid(target) and target.global_position.distance_to(global_position) <= interaction_distance


func _process(_delta: float) -> void:
	var nearby := is_near_player()
	_name_label.visible = nearby
	_hint_label.visible = nearby
	_hint_label.text = "咬牙切换" if can_swap else "清理全部怪物后可切换"
	_hint_label.add_theme_color_override("font_color", Color("#f4f6ff") if can_swap else Color("#c5c8d2"))


func _refresh_visual() -> void:
	if not is_instance_valid(_name_label):
		return
	var catalog := get_node_or_null("/root/WeaponCatalog")
	if catalog == null:
		return
	var rarity := StringName(weapon.get("rarity", &"C"))
	var color: Color = catalog.rarity_color(rarity)
	var texture_path := String(weapon.get("texture_path", "res://assets/weapons/generic_staff.png"))
	var loaded_texture := load(texture_path) as Texture2D
	if loaded_texture != null:
		_sprite.texture = _cropped_texture(loaded_texture)
		_sprite.scale = Vector2.ONE * (DISPLAY_HEIGHT / maxf(_sprite.texture.get_width(), _sprite.texture.get_height()))
	_name_label.text = catalog.display_label(weapon)
	_name_label.add_theme_color_override("font_color", color)
	_hint_label.add_theme_color_override("font_color", Color("#f4f6ff") if can_swap else Color("#c5c8d2"))
	_sprite.modulate = Color.WHITE


func _cropped_texture(source: Texture2D) -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	var source_size := source.get_size()
	var crop_width := source_size.x * 0.38
	atlas.region = Rect2((source_size.x - crop_width) * 0.5, 0.0, crop_width, source_size.y)
	return atlas
