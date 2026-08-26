class_name SpriteSheetAnimationBuilder
extends RefCounted


static func build_from_rows(texture: Texture2D, row_specs: Array, column_count: int = 4) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	if texture == null or row_specs.is_empty() or column_count <= 0:
		return frames
	var cell_size := texture.get_size() / Vector2(float(column_count), float(row_specs.size()))
	for row_index in range(row_specs.size()):
		var spec: Dictionary = row_specs[row_index]
		var animation_name := StringName(spec.get("name", "row_%d" % row_index))
		var region_y := float(spec.get("region_y", float(row_index) * cell_size.y))
		var region_height := float(spec.get("region_height", cell_size.y))
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, float(spec.get("speed", 8.0)))
		frames.set_animation_loop(animation_name, bool(spec.get("loop", true)))
		var column_indices: Array = spec.get("columns", [])
		if column_indices.is_empty():
			column_indices = range(column_count)
		for column_value in column_indices:
			var column_index := clampi(int(column_value), 0, column_count - 1)
			var frame_texture := AtlasTexture.new()
			frame_texture.atlas = texture
			# 缩小图集帧时严格限制采样范围，避免把相邻行的一像素边缘
			# 带进当前动画（宝箱 ready 动画底部细缝就是由此产生）。
			frame_texture.filter_clip = true
			frame_texture.region = Rect2(
				Vector2(float(column_index) * cell_size.x, region_y),
				Vector2(cell_size.x, region_height)
			)
			frames.add_frame(animation_name, frame_texture)
	return frames
