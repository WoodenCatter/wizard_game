extends RefCounted


static func intersect_node_segment(
		body: Node2D,
		segment_start: Vector2,
		segment_end: Vector2,
		projectile_radius: float,
		fallback_radius: float = 20.0
) -> Dictionary:
	if not is_instance_valid(body):
		return _miss(segment_end)

	var collision_shapes := _get_collision_shapes(body)
	var active_shapes: Array[CollisionShape2D] = collision_shapes.active
	if active_shapes.is_empty():
		if bool(collision_shapes.found_any):
			return _miss(segment_end)
		return _intersect_circle(
			segment_start,
			segment_end,
			body.global_position,
			projectile_radius + fallback_radius
		)

	var closest_hit := _miss(segment_end)
	for collision_shape in active_shapes:
		var shape_hit := _intersect_shape_segment(
			collision_shape,
			segment_start,
			segment_end,
			projectile_radius,
			fallback_radius
		)
		if bool(shape_hit.get("hit", false)) and float(shape_hit.get("along", INF)) < float(closest_hit.get("along", INF)):
			closest_hit = shape_hit
	return closest_hit


static func _intersect_shape_segment(
		collision_shape: CollisionShape2D,
		segment_start: Vector2,
		segment_end: Vector2,
		projectile_radius: float,
		fallback_radius: float
) -> Dictionary:
	# 在每个碰撞节点的局部坐标里计算，节点的偏移、旋转和缩放都会自动生效。
	var local_start := collision_shape.to_local(segment_start)
	var local_end := collision_shape.to_local(segment_end)
	var scale_x := collision_shape.global_transform.x.length()
	var scale_y := collision_shape.global_transform.y.length()
	var local_projectile_radius := projectile_radius / maxf(0.001, minf(scale_x, scale_y))

	if collision_shape.shape is CircleShape2D:
		var circle := collision_shape.shape as CircleShape2D
		var circle_hit := _intersect_circle(
			local_start,
			local_end,
			Vector2.ZERO,
			circle.radius + local_projectile_radius
		)
		return _to_world_result(circle_hit, collision_shape, segment_start)

	if collision_shape.shape is CapsuleShape2D:
		var capsule := collision_shape.shape as CapsuleShape2D
		var half_axis := maxf(0.0, capsule.height * 0.5 - capsule.radius)
		var closest_points := Geometry2D.get_closest_points_between_segments(
			local_start,
			local_end,
			Vector2(0.0, -half_axis),
			Vector2(0.0, half_axis)
		)
		if closest_points.size() >= 2 and closest_points[0].distance_to(closest_points[1]) <= capsule.radius + local_projectile_radius:
			var hit_point := collision_shape.to_global(closest_points[0])
			return {
				"hit": true,
				"point": hit_point,
				"along": segment_start.distance_to(hit_point),
			}
		return _miss(segment_end)

	# 当前角色和怪物使用圆形或胶囊形；未知形状仍保留安全的兼容判定。
	return _intersect_circle(
		segment_start,
		segment_end,
		collision_shape.global_position,
		projectile_radius + fallback_radius
	)


static func overlaps_node_circle(
		body: Node2D,
		circle_center: Vector2,
		circle_radius: float,
		fallback_radius: float = 20.0
) -> bool:
	if not is_instance_valid(body):
		return false
	var collision_shapes := _get_collision_shapes(body)
	var active_shapes: Array[CollisionShape2D] = collision_shapes.active
	if active_shapes.is_empty():
		if bool(collision_shapes.found_any):
			return false
		return body.global_position.distance_to(circle_center) <= circle_radius + fallback_radius
	for collision_shape in active_shapes:
		if _shape_overlaps_circle(collision_shape, circle_center, circle_radius, fallback_radius):
			return true
	return false


static func _shape_overlaps_circle(
		collision_shape: CollisionShape2D,
		circle_center: Vector2,
		circle_radius: float,
		fallback_radius: float
) -> bool:
	var local_center := collision_shape.to_local(circle_center)
	var scale_x := collision_shape.global_transform.x.length()
	var scale_y := collision_shape.global_transform.y.length()
	var local_circle_radius := circle_radius / maxf(0.001, minf(scale_x, scale_y))
	if collision_shape.shape is CircleShape2D:
		var body_circle := collision_shape.shape as CircleShape2D
		return local_center.length() <= local_circle_radius + body_circle.radius
	if collision_shape.shape is CapsuleShape2D:
		var capsule := collision_shape.shape as CapsuleShape2D
		var half_axis := maxf(0.0, capsule.height * 0.5 - capsule.radius)
		var closest := Geometry2D.get_closest_point_to_segment(
			local_center,
			Vector2(0.0, -half_axis),
			Vector2(0.0, half_axis)
		)
		return local_center.distance_to(closest) <= local_circle_radius + capsule.radius
	if collision_shape.shape is RectangleShape2D:
		var rectangle := collision_shape.shape as RectangleShape2D
		var half_size := rectangle.size * 0.5
		var closest := Vector2(
			clampf(local_center.x, -half_size.x, half_size.x),
			clampf(local_center.y, -half_size.y, half_size.y)
		)
		return local_center.distance_to(closest) <= local_circle_radius
	return collision_shape.global_position.distance_to(circle_center) <= circle_radius + fallback_radius


static func _get_collision_shapes(body: Node2D) -> Dictionary:
	var active_shapes: Array[CollisionShape2D] = []
	var found_any := false
	for child_node in body.get_children():
		var collision_shape := child_node as CollisionShape2D
		if collision_shape == null:
			continue
		found_any = true
		if not collision_shape.disabled and collision_shape.shape != null:
			active_shapes.append(collision_shape)
	return {
		"active": active_shapes,
		"found_any": found_any,
	}


static func _intersect_circle(
		segment_start: Vector2,
		segment_end: Vector2,
		center: Vector2,
		hit_radius: float
) -> Dictionary:
	var closest := Geometry2D.get_closest_point_to_segment(center, segment_start, segment_end)
	if closest.distance_to(center) > hit_radius:
		return _miss(segment_end)
	return {
		"hit": true,
		"point": closest,
		"along": segment_start.distance_to(closest),
	}


static func _to_world_result(local_result: Dictionary, collision_shape: CollisionShape2D, segment_start: Vector2) -> Dictionary:
	if not bool(local_result.get("hit", false)):
		return local_result
	var hit_point := collision_shape.to_global(Vector2(local_result.get("point", Vector2.ZERO)))
	return {
		"hit": true,
		"point": hit_point,
		"along": segment_start.distance_to(hit_point),
	}


static func _miss(segment_end: Vector2) -> Dictionary:
	return {
		"hit": false,
		"point": segment_end,
		"along": INF,
	}
