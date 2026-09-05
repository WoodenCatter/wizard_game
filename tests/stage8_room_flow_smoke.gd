extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	if not is_equal_approx(main.WAVE_TELEGRAPH_DURATION, 0.5):
		_fail("后续波次出生预警没有缩短到0.5秒。")
		return

	if not is_equal_approx(main.room_rect.size.x, main.room_rect.size.y):
		_fail("初始房间不是正方形。")
		return
	if not is_equal_approx(main.room_rect.size.x, 900.0) or main.room_rect.size.x >= main.COMBAT_ROOM_SIZES[0]:
		_fail("初始房间没有缩小到900像素，或仍和最小战斗房一样大。")
		return
	var hub_rect_before_resize: Rect2 = main.room_rect
	main._on_viewport_size_changed()
	if main.room_rect != hub_rect_before_resize:
		_fail("窗口或平板安全区变化会重新放大初始房间。")
		return
	if not is_instance_valid(main.portal) or main.portal.global_position.x <= main.room_rect.get_center().x:
		_fail("初始房间右侧没有生成传送门。")
		return
	var hub_portal_sprite := main.portal.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if hub_portal_sprite == null or hub_portal_sprite.sprite_frames == null or hub_portal_sprite.animation != &"idle":
		_fail("初始房间传送门没有播放像素动画。")
		return
	for portal_animation in [&"idle", &"activate"]:
		if hub_portal_sprite.sprite_frames.get_frame_count(portal_animation) != 4:
			_fail("传送门的%s动画没有正确切分为4帧。" % String(portal_animation))
			return
	var portal_frame := hub_portal_sprite.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture
	if portal_frame == null or portal_frame.atlas.resource_path != "res://assets/effects/portal/room_portal_sheet.png":
		_fail("传送门没有使用新绘制的透明动画图集。")
		return
	if main._camera == null or not main._camera.position_smoothing_enabled:
		_fail("玩家没有启用平滑跟随相机。")
		return
	if not main.room_obstacles.is_empty():
		_fail("初始房间仍然生成了内部墙壁或障碍物。")
		return
	var floor_sprite := main.room_visual.get_node_or_null("ArtRoot/FloorSprite") as Sprite2D
	var wall_sprite := main.room_visual.get_node_or_null("ArtRoot/WallSprite") as Sprite2D
	var workbench_sprite := main.room_visual.get_node_or_null("ArtRoot/WorkbenchSprite") as AnimatedSprite2D
	var terminal_sprite := main.room_visual.get_node_or_null("ArtRoot/SkillTerminalSprite") as AnimatedSprite2D
	var generated_art := main.room_visual.get_node_or_null("GeneratedRoomArt") as Node2D
	if floor_sprite == null or floor_sprite.texture == null or wall_sprite == null or wall_sprite.texture == null:
		_fail("地板或围墙贴图没有接入房间场景。")
		return
	if floor_sprite.texture.resource_path != "res://assets/environment/dungeon_floor_square_tiles.png" or wall_sprite.texture.resource_path != "res://assets/environment/dungeon_wall_tile.png":
		_fail("房间没有保留规则方砖地板，或围墙没有恢复成原先的蓝灰砖墙。")
		return
	if workbench_sprite == null or terminal_sprite == null or workbench_sprite.sprite_frames == null or terminal_sprite.sprite_frames == null:
		_fail("成长法阵或星术法阵动画没有接入初始房间。")
		return
	if workbench_sprite.animation != &"growth" or terminal_sprite.animation != &"astral" or not workbench_sprite.is_playing() or not terminal_sprite.is_playing():
		_fail("两个初始房间法阵没有播放各自的循环动画。")
		return
	for circle_animation in [&"growth", &"astral"]:
		var circle_sprite: AnimatedSprite2D = workbench_sprite if circle_animation == &"growth" else terminal_sprite
		if circle_sprite.sprite_frames.get_frame_count(circle_animation) != 4:
			_fail("法阵的%s动画没有正确切分为4帧。" % String(circle_animation))
			return
	var circle_frame := workbench_sprite.sprite_frames.get_frame_texture(&"growth", 0) as AtlasTexture
	if circle_frame == null or circle_frame.atlas.resource_path != "res://assets/effects/hub/hub_magic_circles_sheet.png":
		_fail("初始房间法阵没有使用新绘制的透明动画图集。")
		return
	if generated_art == null or generated_art.get_child_count() != 6:
		_fail("初始房间没有生成四段边界贴图、纪念碑和冒险指南木牌。")
		return
	if generated_art.get_node_or_null("Monument") == null or generated_art.get_node_or_null("GuideSign") == null:
		_fail("初始房间缺少纪念碑或冒险指南木牌。")
		return
	var playable_rect: Rect2 = main.room_visual.get_playable_rect()
	var expected_playable_rect: Rect2 = main.room_rect.grow(-float(main.room_visual.WALL_VISUAL_THICKNESS))
	if playable_rect != expected_playable_rect:
		_fail("外围墙贴图与实际可通行边界没有使用相同厚度。")
		return
	var inside_left_wall := Vector2(main.room_rect.position.x + 20.0, main.room_rect.get_center().y)
	if main.room_visual.is_point_clear(inside_left_wall, 0.0):
		_fail("玩家仍能进入外围墙贴图占据的区域。")
		return
	var boundary_trace: Dictionary = main.room_visual.raycast_environment(main.room_rect.get_center(), Vector2.LEFT, main.room_rect.size.x, 0.0)
	if not bool(boundary_trace.get("hit", false)) or absf(Vector2(boundary_trace.position).x - playable_rect.position.x) > 0.1:
		_fail("投射物射线没有在外围墙的内边缘停止。")
		return
	if main._camera.limit_left >= main.room_rect.position.x or main._camera.limit_right <= main.room_rect.end.x:
		_fail("相机仍被限制在房间内部，玩家在边缘时无法保持居中。")
		return
	if (main.player.collision_mask & 4) == 0:
		_fail("玩家没有与房间障碍物碰撞。")
		return

	main._run_seed = 884422
	main._force_next_chest = true
	main._force_next_elite = true
	main._enter_combat_room(1)
	if main.room_rect.size.x not in main.COMBAT_ROOM_SIZES or not is_equal_approx(main.room_rect.size.x, main.room_rect.size.y):
		_fail("战斗房没有从预设尺寸中生成随机正方形。")
		return
	if main.room_obstacles.size() < 2 or main.room_obstacles.size() > 6:
		_fail("战斗房随机障碍物数量不在2到6之间。")
		return
	if get_nodes_in_group("room_geometry").size() < main.room_obstacles.size() + 4:
		_fail("障碍物或四周墙体没有生成实体碰撞。")
		return
	if generated_art.get_child_count() != main.room_obstacles.size() + 4:
		_fail("随机障碍物或四周边界没有生成对应围墙贴图。")
		return
	if is_instance_valid(main.portal):
		_fail("战斗开始时不应该存在出口传送门。")
		return
	main.player.global_position = main.room_rect.get_center()
	main._camera.reset_smoothing()
	await process_frame
	var tracked_enemy: GrayboxEnemy = main.enemies[0]
	tracked_enemy.global_position = main.player.global_position + Vector2(main._get_attack_range() + 180.0, 0.0)
	main._update_offscreen_indicators()
	var enemy_indicator_found := false
	for indicator in main._offscreen_indicator_layer.get_indicator_entries():
		if StringName(indicator.get("kind", &"")) == &"enemy" and Vector2(indicator.get("world_position", Vector2.ZERO)).is_equal_approx(tracked_enemy.global_position):
			enemy_indicator_found = Vector2(indicator.get("direction", Vector2.ZERO)).dot(Vector2.RIGHT) > 0.9
	if not enemy_indicator_found:
		_fail("相机外的敌人没有在屏幕右侧生成红色方向提示。")
		return
	if main._total_waves < 2 or main._total_waves > 4 or main._current_wave != 1:
		_fail("每个战斗房没有生成2到4波敌人。")
		return
	if not main._room_has_chest or not is_instance_valid(main.chest) or not main.chest.locked:
		_fail("强制宝箱没有在随机位置以锁定状态生成。")
		return
	var chest_sprite := main.chest.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if chest_sprite == null or chest_sprite.sprite_frames == null or chest_sprite.animation != &"locked":
		_fail("宝箱没有以锁定动画开始。")
		return
	var chest_frame := chest_sprite.sprite_frames.get_frame_texture(&"locked", 0) as AtlasTexture
	if chest_frame == null or chest_frame.atlas.resource_path != "res://assets/props/chest_front_sheet.png":
		_fail("宝箱没有切换为正面视角动画图集。")
		return
	for chest_animation in [&"locked", &"ready", &"open"]:
		if chest_sprite.sprite_frames.get_frame_count(chest_animation) != 4:
			_fail("宝箱的%s动画没有正确切分为4帧。" % String(chest_animation))
			return
	if chest_sprite.scale.x >= 0.2:
		_fail("宝箱贴图尺寸过大，没有保持略小于怪物。")
		return
	var legacy_chest_position := Vector2(main.room_rect.get_center().x - 30.0, main.room_rect.position.y + 92.0)
	if main.chest.global_position.distance_to(legacy_chest_position) < 2.0 or not main.room_visual.is_point_clear(main.chest.global_position, 70.0):
		_fail("宝箱仍在旧固定位置，或被生成到了障碍物中。")
		return

	var obstacle: Rect2 = main.room_obstacles[0]
	var ray_start := Vector2(obstacle.position.x - 70.0, obstacle.get_center().y)
	var ray_hit: Dictionary = main.room_visual.raycast_environment(ray_start, Vector2.RIGHT, obstacle.size.x + 140.0, 5.0)
	if not bool(ray_hit.get("hit", false)) or float(ray_hit.distance) >= obstacle.size.x + 140.0:
		_fail("弹道检测没有识别房间障碍物。")
		return
	var steered: Vector2 = main.room_visual.steer_direction(ray_start, Vector2.RIGHT, 27.0, 90.0)
	if steered.dot(Vector2.RIGHT) > 0.999:
		_fail("怪物朝障碍物移动时没有改变行进方向。")
		return

	var saw_elite_in_final_wave := false
	var safety := 0
	while not main.room_cleared and safety < 6:
		safety += 1
		if main._current_wave == main._total_waves:
			for final_enemy in main.enemies:
				if final_enemy.is_elite:
					saw_elite_in_final_wave = true
		for enemy in main.enemies.duplicate():
			enemy.take_damage(99999.0)
		if main.room_cleared:
			break
		if not main._wave_transitioning or main._spawn_markers.is_empty():
			_fail("当前波清空后没有显示下一波出生标记。")
			return
		main._update_wave_sequence(main.WAVE_TELEGRAPH_DURATION * 0.5)
		if not main.enemies.is_empty():
			_fail("出生预警结束前怪物提前出现。")
			return
		main._update_wave_sequence(main.WAVE_TELEGRAPH_DURATION * 0.51)
		if main.enemies.is_empty():
			_fail("出生预警结束后下一波没有刷新。")
			return
	if not main.room_cleared or safety >= 6:
		_fail("完成全部波次后房间没有结算。")
		return
	if not saw_elite_in_final_wave:
		_fail("精英怪没有被安排在最后一波。")
		return
	if not is_instance_valid(main.portal) or not main.portal.global_position.is_equal_approx(main.room_rect.get_center()):
		_fail("最后一波结束后没有在房间中央生成传送门。")
		return
	if main.chest.locked:
		_fail("最后一波结束后宝箱没有解锁。")
		return
	if chest_sprite.animation != &"ready":
		_fail("最后一波结束后宝箱没有切换到可开启动画。")
		return
	main.chest.global_position = main.player.global_position + Vector2(main._get_attack_range() + 170.0, 0.0)
	main._update_offscreen_indicators()
	var chest_indicator_found := false
	for indicator in main._offscreen_indicator_layer.get_indicator_entries():
		if StringName(indicator.get("kind", &"")) == &"chest":
			chest_indicator_found = Vector2(indicator.get("direction", Vector2.ZERO)).dot(Vector2.RIGHT) > 0.9
	if not chest_indicator_found:
		_fail("已解锁且位于相机外的宝箱没有生成金色方向提示。")
		return

	main.player.take_damage(6.0)
	var health_before: float = main.player.health
	var coins_before: int = main._coins.size()
	var weapons_before: int = main._weapon_pickups.size()
	main._force_chest_potion = true
	main._open_chest()
	if chest_sprite.animation != &"open" or not chest_sprite.is_playing():
		_fail("开启宝箱时没有播放开盖动画。")
		return
	if not is_instance_valid(main.health_potion):
		_fail("强制血瓶宝箱没有生成血瓶。")
		return
	var potion_sprite := main.health_potion.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	if potion_sprite == null or potion_sprite.texture == null or potion_sprite.texture.resource_path != "res://assets/props/health_potion.png":
		_fail("血瓶没有使用新绘制的正式贴图。")
		return
	if main._coins.size() != coins_before or main._weapon_pickups.size() != weapons_before:
		_fail("宝箱掉落血瓶时仍然生成了货币或法杖奖励。")
		return
	main.player.global_position = main.health_potion.global_position
	main._interact()
	if not is_equal_approx(main.player.health, minf(main.player.max_health, health_before + 5.0)) or is_instance_valid(main.health_potion):
		_fail("咬牙饮用血瓶没有恢复5点生命或血瓶未消失。")
		return

	main._clear_weapon_pickups()
	var next_room: int = main.room_number + 1
	main.player.global_position = main.portal.global_position
	var exiting_portal: RoomPortal = main.portal
	var exiting_portal_sprite := exiting_portal.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	main._interact()
	if not exiting_portal.is_activating() or exiting_portal_sprite.animation != &"activate" or main.room_number == next_room:
		_fail("进入传送门时没有先播放启动动画，或房间切换发生得过早。")
		return
	await create_timer(0.55).timeout
	if main.room_number != next_room or main.room_cleared or is_instance_valid(main.portal):
		_fail("咬牙进入中央传送门后没有生成下一战斗房。")
		return

	print("STAGE8_ROOM_FLOW_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE8_ROOM_FLOW_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
