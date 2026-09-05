class_name GrayboxRoomVisual
extends Node2D

const GEOMETRY_COLLISION_LAYER := 4
const FLOOR_TEXTURE := preload("res://assets/environment/dungeon_floor_square_tiles.png")
const WALL_TEXTURE := preload("res://assets/environment/dungeon_wall_tile.png")
const ANIMATION_VALIDATOR := preload("res://scripts/utils/authored_animation_validator.gd")
const UI_FONT := preload("res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf")
const HUB_LANDMARK_SCRIPT := preload("res://scripts/world/hub_landmark.gd")
const FLOOR_TILE_SCALE := 0.24
const WALL_TILE_SCALE := 0.11
const WALL_VISUAL_THICKNESS := 38.0

var room_rect := Rect2(40.0, -240.0, 1200.0, 1200.0)
var is_hub := true
var obstacle_rects: Array[Rect2] = []
var _floor_sprite: Sprite2D
var _wall_sprite: Sprite2D
var _workbench_sprite: AnimatedSprite2D
var _skill_terminal_sprite: AnimatedSprite2D
var _generated_art_root: Node2D
var _collision_root: Node2D
var _workbench_visual_valid := false
var _skill_terminal_visual_valid := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_floor_sprite = get_node_or_null("ArtRoot/FloorSprite") as Sprite2D
	_wall_sprite = get_node_or_null("ArtRoot/WallSprite") as Sprite2D
	_workbench_sprite = get_node_or_null("ArtRoot/WorkbenchSprite") as AnimatedSprite2D
	_skill_terminal_sprite = get_node_or_null("ArtRoot/SkillTerminalSprite") as AnimatedSprite2D
	_generated_art_root = Node2D.new()
	_generated_art_root.name = "GeneratedRoomArt"
	add_child(_generated_art_root)
	_collision_root = Node2D.new()
	_collision_root.name = "GeneratedCollision"
	add_child(_collision_root)
	_configure_hub_circle_animations()
	_apply_prop_art()
	_rebuild_art()
	_rebuild_collision()
	queue_redraw()


func configure(bounds: Rect2, hub: bool, _legacy_doors_open: bool = true, layout_obstacles: Array[Rect2] = []) -> void:
	var layout_changed := room_rect != bounds or is_hub != hub or obstacle_rects != layout_obstacles
	room_rect = bounds
	is_hub = hub
	obstacle_rects = layout_obstacles.duplicate()
	if layout_changed and is_node_ready():
		_rebuild_art()
		_rebuild_collision()
	queue_redraw()


func _apply_prop_art() -> void:
	if is_instance_valid(_wall_sprite):
		# 这个隐藏槽位保留给编辑器和测试识别；实际边界与障碍按房间尺寸动态铺设。
		_wall_sprite.texture = WALL_TEXTURE
		_wall_sprite.visible = false
	if is_instance_valid(_workbench_sprite):
		_workbench_sprite.position = workbench_position()
		_workbench_sprite.scale = Vector2.ONE * 0.31
		_workbench_sprite.visible = is_hub and _workbench_visual_valid
	if is_instance_valid(_skill_terminal_sprite):
		_skill_terminal_sprite.position = skill_terminal_position()
		_skill_terminal_sprite.scale = Vector2.ONE * 0.31
		_skill_terminal_sprite.visible = is_hub and _skill_terminal_visual_valid


func _configure_hub_circle_animations() -> void:
	_workbench_visual_valid = ANIMATION_VALIDATOR.require_animations(_workbench_sprite, [&"growth"], "成长法阵")
	if is_instance_valid(_workbench_sprite):
		_workbench_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _workbench_visual_valid:
			_workbench_sprite.play(&"growth")
	_skill_terminal_visual_valid = ANIMATION_VALIDATOR.require_animations(_skill_terminal_sprite, [&"astral"], "星术法阵")
	if is_instance_valid(_skill_terminal_sprite):
		_skill_terminal_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _skill_terminal_visual_valid:
			_skill_terminal_sprite.play(&"astral")


func _rebuild_art() -> void:
	if not is_instance_valid(_generated_art_root):
		return
	for child in _generated_art_root.get_children():
		child.free()
	_configure_tiled_sprite(_floor_sprite, FLOOR_TEXTURE, room_rect, FLOOR_TILE_SCALE)
	if is_instance_valid(_workbench_sprite):
		_workbench_sprite.position = workbench_position()
		_workbench_sprite.visible = is_hub and _workbench_visual_valid
	if is_instance_valid(_skill_terminal_sprite):
		_skill_terminal_sprite.position = skill_terminal_position()
		_skill_terminal_sprite.visible = is_hub and _skill_terminal_visual_valid
	if is_hub:
		_add_hub_landmark(monument_position(), HubLandmark.Kind.MONUMENT, "Monument")
		_add_hub_landmark(guide_sign_position(), HubLandmark.Kind.GUIDE_SIGN, "GuideSign")

	for wall_rect in _boundary_wall_rects():
		_add_tiled_wall(wall_rect)
	for obstacle in obstacle_rects:
		_add_tiled_wall(obstacle)


func _configure_tiled_sprite(sprite: Sprite2D, texture: Texture2D, rect: Rect2, tile_scale: float) -> void:
	if not is_instance_valid(sprite):
		return
	sprite.texture = texture
	sprite.position = rect.get_center()
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Vector2.ZERO, rect.size / tile_scale)
	sprite.scale = Vector2.ONE * tile_scale
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED


func _add_tiled_wall(rect: Rect2) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "WallTile"
	_generated_art_root.add_child(sprite)
	_configure_tiled_sprite(sprite, WALL_TEXTURE, rect, WALL_TILE_SCALE)


func _boundary_wall_rects() -> Array[Rect2]:
	var top_wall := Rect2(room_rect.position, Vector2(room_rect.size.x, WALL_VISUAL_THICKNESS))
	var bottom_wall := Rect2(
		Vector2(room_rect.position.x, room_rect.end.y - WALL_VISUAL_THICKNESS),
		Vector2(room_rect.size.x, WALL_VISUAL_THICKNESS)
	)
	var side_height := maxf(0.0, room_rect.size.y - WALL_VISUAL_THICKNESS * 2.0)
	var left_wall := Rect2(
		room_rect.position + Vector2(0.0, WALL_VISUAL_THICKNESS),
		Vector2(WALL_VISUAL_THICKNESS, side_height)
	)
	var right_wall := Rect2(
		Vector2(room_rect.end.x - WALL_VISUAL_THICKNESS, room_rect.position.y + WALL_VISUAL_THICKNESS),
		Vector2(WALL_VISUAL_THICKNESS, side_height)
	)
	return [top_wall, bottom_wall, left_wall, right_wall]


func get_playable_rect(clearance: float = 0.0) -> Rect2:
	return room_rect.grow(-(WALL_VISUAL_THICKNESS + maxf(0.0, clearance)))


func workbench_position() -> Vector2:
	return room_rect.get_center() + Vector2(-260.0, -145.0)


func skill_terminal_position() -> Vector2:
	return room_rect.get_center() + Vector2(-260.0, 145.0)


func monument_position() -> Vector2:
	return room_rect.get_center() + Vector2(260.0, -170.0)


func guide_sign_position() -> Vector2:
	return room_rect.get_center()


func hub_portal_position() -> Vector2:
	return room_rect.get_center() + Vector2(260.0, 135.0)


func hub_player_spawn_position() -> Vector2:
	# 两座法阵之间留出清晰的复活点，玩家出生后不会立即触发任一交互。
	return room_rect.get_center() + Vector2(-260.0, 0.0)


func right_door_position() -> Vector2:
	# 兼容旧测试和旧调用；房门已由初始房间传送门替代。
	return hub_portal_position()


func _add_hub_landmark(world_position: Vector2, kind: HubLandmark.Kind, node_name: String) -> void:
	var landmark := HUB_LANDMARK_SCRIPT.new() as HubLandmark
	landmark.name = node_name
	landmark.position = world_position
	landmark.configure(kind)
	_generated_art_root.add_child(landmark)


func is_point_clear(point: Vector2, clearance: float = 26.0) -> bool:
	if not get_playable_rect(clearance).has_point(point):
		return false
	for obstacle in obstacle_rects:
		if obstacle.grow(clearance).has_point(point):
			return false
	return true


func can_move_toward(origin: Vector2, direction: Vector2, distance: float, clearance: float = 26.0) -> bool:
	if direction.is_zero_approx():
		return true
	var normalized := direction.normalized()
	return is_point_clear(origin + normalized * distance * 0.55, clearance) and is_point_clear(origin + normalized * distance, clearance)


func steer_direction(origin: Vector2, desired_direction: Vector2, clearance: float = 26.0, look_ahead: float = 74.0) -> Vector2:
	if desired_direction.is_zero_approx():
		return Vector2.ZERO
	var desired := desired_direction.normalized()
	if can_move_toward(origin, desired, look_ahead, clearance):
		return desired
	var side_sign := 1.0 if int(absf(origin.x * 13.0 + origin.y * 7.0)) % 2 == 0 else -1.0
	for angle_degrees in [38.0, -38.0, 72.0, -72.0, 108.0, -108.0, 145.0, -145.0]:
		var candidate := desired.rotated(deg_to_rad(angle_degrees * side_sign))
		if can_move_toward(origin, candidate, look_ahead, clearance):
			return candidate
	return -desired


func raycast_environment(origin: Vector2, direction: Vector2, distance_limit: float, clearance: float = 0.0) -> Dictionary:
	var normalized := direction.normalized()
	if normalized.is_zero_approx() or distance_limit <= 0.0:
		return {"hit": false, "position": origin, "normal": Vector2.ZERO, "distance": 0.0}
	var best_distance := distance_limit
	var best_normal := Vector2.ZERO
	var best_rect := Rect2()
	var best_kind := &"none"
	var hit_something := false
	var playable_bounds := get_playable_rect(clearance)
	var boundary_hit := _room_boundary_hit(origin, normalized, best_distance, playable_bounds)
	if bool(boundary_hit.get("hit", false)):
		best_distance = float(boundary_hit.distance)
		best_normal = Vector2(boundary_hit.normal)
		best_rect = playable_bounds
		best_kind = &"boundary"
		hit_something = true
	for obstacle in obstacle_rects:
		var expanded_obstacle := obstacle.grow(clearance)
		var obstacle_hit := _ray_rect_hit(origin, normalized, best_distance, expanded_obstacle)
		if bool(obstacle_hit.get("hit", false)) and float(obstacle_hit.distance) < best_distance:
			best_distance = float(obstacle_hit.distance)
			best_normal = Vector2(obstacle_hit.normal)
			best_rect = expanded_obstacle
			best_kind = &"obstacle"
			hit_something = true
	return {
		"hit": hit_something,
		"position": origin + normalized * best_distance,
		"normal": best_normal,
		"distance": best_distance,
		"kind": best_kind,
		"rect": best_rect,
	}


func is_path_clear(origin: Vector2, target: Vector2, clearance: float = 26.0) -> bool:
	var offset := target - origin
	var distance := offset.length()
	if distance <= 1.0:
		return true
	var hit := raycast_environment(origin, offset, maxf(0.1, distance - 0.5), clearance)
	return not bool(hit.get("hit", false))


func build_obstacle_bypass_route(origin: Vector2, target: Vector2, clearance: float = 26.0) -> PackedVector2Array:
	var offset := target - origin
	if offset.length() <= 1.0 or is_path_clear(origin, target, clearance):
		return PackedVector2Array()
	var hit := raycast_environment(origin, offset, offset.length(), clearance)
	if StringName(hit.get("kind", &"none")) != &"obstacle":
		return PackedVector2Array()
	var blocked_rect := Rect2(hit.get("rect", Rect2())).grow(16.0)
	# 靠近外围墙的障碍物可能让扩展后的墙角略微越过可活动区。把绕行点钳制在
	# 边界内侧，仍保留已计入clearance的安全间距，避免直接放弃一条可行路线。
	var route_bounds := get_playable_rect(clearance).grow(-2.0)
	var top_left := Vector2(
		clampf(blocked_rect.position.x, route_bounds.position.x, route_bounds.end.x),
		clampf(blocked_rect.position.y, route_bounds.position.y, route_bounds.end.y)
	)
	var top_right := Vector2(
		clampf(blocked_rect.end.x, route_bounds.position.x, route_bounds.end.x),
		clampf(blocked_rect.position.y, route_bounds.position.y, route_bounds.end.y)
	)
	var bottom_right := Vector2(
		clampf(blocked_rect.end.x, route_bounds.position.x, route_bounds.end.x),
		clampf(blocked_rect.end.y, route_bounds.position.y, route_bounds.end.y)
	)
	var bottom_left := Vector2(
		clampf(blocked_rect.position.x, route_bounds.position.x, route_bounds.end.x),
		clampf(blocked_rect.end.y, route_bounds.position.y, route_bounds.end.y)
	)
	var candidates: Array[PackedVector2Array] = [
		PackedVector2Array([top_left, top_right]),
		PackedVector2Array([top_right, top_left]),
		PackedVector2Array([top_right, bottom_right]),
		PackedVector2Array([bottom_right, top_right]),
		PackedVector2Array([bottom_left, bottom_right]),
		PackedVector2Array([bottom_right, bottom_left]),
		PackedVector2Array([top_left, bottom_left]),
		PackedVector2Array([bottom_left, top_left]),
	]
	var best_route := PackedVector2Array()
	var best_length := INF
	for route in candidates:
		var first := route[0]
		var second := route[1]
		if not is_path_clear(origin, first, clearance):
			continue
		if not is_path_clear(first, second, clearance):
			continue
		if not is_path_clear(second, target, clearance):
			continue
		var route_length := origin.distance_to(first) + first.distance_to(second) + second.distance_to(target)
		if route_length < best_length:
			best_length = route_length
			best_route = route
	return best_route


func _room_boundary_hit(origin: Vector2, direction: Vector2, distance_limit: float, bounds: Rect2) -> Dictionary:
	var best := distance_limit
	var normal := Vector2.ZERO
	if direction.x > 0.0001:
		var distance_right := (bounds.end.x - origin.x) / direction.x
		if distance_right >= 0.0 and distance_right < best:
			best = distance_right
			normal = Vector2.LEFT
	elif direction.x < -0.0001:
		var distance_left := (bounds.position.x - origin.x) / direction.x
		if distance_left >= 0.0 and distance_left < best:
			best = distance_left
			normal = Vector2.RIGHT
	if direction.y > 0.0001:
		var distance_bottom := (bounds.end.y - origin.y) / direction.y
		if distance_bottom >= 0.0 and distance_bottom < best:
			best = distance_bottom
			normal = Vector2.UP
	elif direction.y < -0.0001:
		var distance_top := (bounds.position.y - origin.y) / direction.y
		if distance_top >= 0.0 and distance_top < best:
			best = distance_top
			normal = Vector2.DOWN
	return {"hit": normal != Vector2.ZERO, "distance": best, "normal": normal}


func _ray_rect_hit(origin: Vector2, direction: Vector2, distance_limit: float, rect: Rect2) -> Dictionary:
	var near_time := 0.0
	var far_time := distance_limit
	var hit_normal := Vector2.ZERO
	if absf(direction.x) < 0.0001:
		if origin.x < rect.position.x or origin.x > rect.end.x:
			return {"hit": false}
	else:
		var near_x := (rect.position.x - origin.x) / direction.x
		var far_x := (rect.end.x - origin.x) / direction.x
		var normal_x := Vector2.LEFT
		if near_x > far_x:
			var swap_x := near_x
			near_x = far_x
			far_x = swap_x
			normal_x = Vector2.RIGHT
		if near_x > near_time:
			near_time = near_x
			hit_normal = normal_x
		far_time = minf(far_time, far_x)
		if near_time > far_time:
			return {"hit": false}
	if absf(direction.y) < 0.0001:
		if origin.y < rect.position.y or origin.y > rect.end.y:
			return {"hit": false}
	else:
		var near_y := (rect.position.y - origin.y) / direction.y
		var far_y := (rect.end.y - origin.y) / direction.y
		var normal_y := Vector2.UP
		if near_y > far_y:
			var swap_y := near_y
			near_y = far_y
			far_y = swap_y
			normal_y = Vector2.DOWN
		if near_y > near_time:
			near_time = near_y
			hit_normal = normal_y
		far_time = minf(far_time, far_y)
		if near_time > far_time:
			return {"hit": false}
	if near_time <= 0.001 or near_time > distance_limit:
		return {"hit": false}
	return {"hit": true, "distance": near_time, "normal": hit_normal}


func _rebuild_collision() -> void:
	if not is_instance_valid(_collision_root):
		return
	for child in _collision_root.get_children():
		child.free()
	# 外围墙贴图占据房间内部一圈；碰撞必须与这四段贴图使用完全相同的矩形。
	for wall_rect in _boundary_wall_rects():
		_add_collision_rect(wall_rect)
	for obstacle in obstacle_rects:
		_add_collision_rect(obstacle)


func _add_collision_rect(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = GEOMETRY_COLLISION_LAYER
	body.collision_mask = 0
	body.position = rect.get_center()
	body.add_to_group("room_geometry")
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	shape_node.shape = shape
	body.add_child(shape_node)
	_collision_root.add_child(body)


func _draw() -> void:
	# 相机始终尽量以玩家为中心，因此走到边缘时会看到房间外区域。
	# 外部使用纯黑，明确告诉玩家这里已经超出可活动范围。
	draw_rect(room_rect.grow(1600.0), Color.BLACK)
	var has_floor_art := is_instance_valid(_floor_sprite) and _floor_sprite.texture != null
	var has_wall_art := is_instance_valid(_wall_sprite) and _wall_sprite.texture != null
	if not has_floor_art:
		draw_rect(room_rect, Color("#252e3d"))
		for x in range(int(room_rect.position.x), int(room_rect.end.x), 64):
			draw_line(Vector2(x, room_rect.position.y), Vector2(x, room_rect.end.y), Color(0.2, 0.25, 0.33, 0.35), 1.0)
		for y in range(int(room_rect.position.y), int(room_rect.end.y), 64):
			draw_line(Vector2(room_rect.position.x, y), Vector2(room_rect.end.x, y), Color(0.2, 0.25, 0.33, 0.35), 1.0)
	if not has_wall_art:
		draw_rect(room_rect, Color("#64748b"), false, 22.0)
	for obstacle_index in range(obstacle_rects.size()):
		_draw_obstacle(obstacle_rects[obstacle_index], obstacle_index, has_wall_art)
	var has_growth_circle := _workbench_visual_valid
	var has_astral_circle := _skill_terminal_visual_valid
	if is_hub and not has_growth_circle:
		_draw_workbench()
	if is_hub and not has_astral_circle:
		_draw_skill_terminal()
	if is_hub:
		draw_string(UI_FONT, workbench_position() + Vector2(-48.0, 76.0), "成长法阵", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color("#b9ffbd"))
		draw_string(UI_FONT, skill_terminal_position() + Vector2(-48.0, 76.0), "星术法阵", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color("#e2c7ff"))


func _draw_obstacle(rect: Rect2, index: int, has_wall_art: bool = false) -> void:
	draw_rect(Rect2(rect.position + Vector2(7.0, 9.0), rect.size), Color(0.0, 0.0, 0.0, 0.26))
	if has_wall_art:
		return
	var base_color := Color("#4d5b68") if index % 2 == 0 else Color("#5f554d")
	var face := Rect2(rect.position - Vector2(0.0, 8.0), rect.size - Vector2(0.0, 4.0))
	draw_rect(face, base_color)
	draw_line(face.position + Vector2(5.0, 5.0), Vector2(face.end.x - 5.0, face.position.y + 5.0), base_color.lightened(0.28), 5.0, true)
	draw_rect(face, base_color.darkened(0.28), false, 4.0)
	for crack_index in range(2):
		var crack_x := lerpf(face.position.x + 20.0, face.end.x - 20.0, float(crack_index + 1) / 3.0)
		draw_line(Vector2(crack_x, face.position.y + 10.0), Vector2(crack_x - 8.0, face.end.y - 8.0), base_color.darkened(0.18), 2.0, true)


func _draw_workbench() -> void:
	var center := workbench_position()
	draw_rect(Rect2(center - Vector2(64.0, 28.0), Vector2(128.0, 56.0)), Color("#8b5e3c"))
	draw_rect(Rect2(center - Vector2(72.0, 35.0), Vector2(144.0, 16.0)), Color("#c28a57"))
	draw_circle(center + Vector2(34.0, -34.0), 12.0, Color("#6ee7f5"))
	draw_string(UI_FONT, center + Vector2(-48.0, 56.0), "成长法阵", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color("#b9ffbd"))


func _draw_skill_terminal() -> void:
	var center := skill_terminal_position()
	draw_ellipse(center + Vector2(0.0, 31.0), 47.0, 12.0, Color(0.0, 0.0, 0.0, 0.30))
	draw_rect(Rect2(center - Vector2(38.0, 30.0), Vector2(76.0, 62.0)), Color("#27375e"))
	draw_rect(Rect2(center - Vector2(30.0, 22.0), Vector2(60.0, 38.0)), Color("#10213f"))
	draw_circle(center + Vector2.ZERO, 17.0, Color(0.35, 0.78, 1.0, 0.16))
	draw_arc(center, 17.0, 0.0, TAU, 32, Color("#85d9ff"), 3.0, true)
	for rune_index in range(4):
		var direction := Vector2.from_angle(TAU * float(rune_index) / 4.0 + PI * 0.25)
		draw_circle(center + direction * 10.0, 2.5, Color("#d6b3ff"))
	draw_line(center + Vector2(-28.0, -21.0), center + Vector2(28.0, -21.0), Color("#9e7cff"), 3.0, true)
	draw_string(UI_FONT, center + Vector2(-48.0, 58.0), "星术法阵", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, Color("#e2c7ff"))
