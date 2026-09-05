extends RefCounted


static func require_animations(
		sprite: AnimatedSprite2D,
		required_animations: Array[StringName],
		owner_label: String
) -> bool:
	if not is_instance_valid(sprite):
		push_warning("%s 缺少 AnimatedSprite2D 节点，已使用灰盒视觉。" % owner_label)
		return false

	var missing := PackedStringArray()
	if sprite.sprite_frames == null:
		for animation_name in required_animations:
			missing.append(String(animation_name))
	else:
		for animation_name in required_animations:
			if not sprite.sprite_frames.has_animation(animation_name):
				missing.append(String(animation_name))
			elif sprite.sprite_frames.get_frame_count(animation_name) <= 0:
				missing.append("%s（无帧）" % String(animation_name))

	if missing.is_empty():
		sprite.visible = true
		return true

	sprite.visible = false
	push_warning("%s 缺少必要动画：%s。已隐藏不完整精灵并使用灰盒视觉。" % [owner_label, "、".join(missing)])
	return false
