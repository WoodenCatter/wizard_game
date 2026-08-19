extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state := root.get_node_or_null("GameState")
	var audio := root.get_node_or_null("AudioManager")
	var bridge := root.get_node_or_null("HeadsetBridge")
	if state == null or audio == null or bridge == null:
		_fail("GameState、AudioManager或HeadsetBridge自动加载失败。")
		return
	if audio.process_mode != Node.PROCESS_MODE_PAUSABLE or audio.bgm_player.process_mode != Node.PROCESS_MODE_PAUSABLE:
		_fail("音频管理器没有遵守全局暂停规则。")
		return
	if AudioServer.get_bus_index(&"Music") < 0 or AudioServer.get_bus_index(&"SFX") < 0:
		_fail("Music或SFX音频总线没有创建。")
		return
	state.set_setting(&"music_volume", 0.25)
	var music_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))
	if not is_equal_approx(music_db, linear_to_db(0.25)):
		_fail("永久音乐音量没有应用到音频总线。")
		return

	var rules: Resource = load("res://data/rooms/default_room_rules.tres")
	var archetype: Resource = load("res://data/enemies/graybox_slime.tres")
	if rules == null or archetype == null:
		_fail("房间规则或怪物配置资源无法加载。")
		return
	if int(rules.call("normal_enemy_count", 1)) != 3 or int(rules.call("normal_enemy_count", 4)) != 4:
		_fail("数据化房间敌人数量规则不正确。")
		return
	if float(archetype.call("health_for_room", 1, true)) != 45.0 or float(archetype.call("damage_for_room", 1, true)) != 3.0:
		_fail("数据化精英怪三倍属性不正确。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	if main.get_node_or_null("Player/VisualRoot/AnimatedSprite2D") == null or main.get_node_or_null("Player/VisualRoot/AnimationPlayer") == null:
		_fail("玩家场景缺少素材或动画插槽。")
		return
	if main.get_node_or_null("RoomVisual/ArtRoot/FloorSprite") == null:
		_fail("房间场景缺少环境素材插槽。")
		return
	if main._safe_ui_root == null or not is_equal_approx(main._safe_ui_root.anchor_right, 1.0):
		_fail("平板安全区域容器没有建立。")
		return

	main._force_next_elite = true
	main._enter_combat_room(1)
	if main.enemies.size() != 4 or main.enemies[-1].archetype != archetype:
		_fail("主场景没有使用独立怪物场景或配置资源。")
		return
	if main.enemies[-1].get_node_or_null("VisualRoot/AnimatedSprite2D") == null:
		_fail("怪物场景缺少素材插槽。")
		return
	if bool(main.room_visual.doors_open):
		_fail("战斗开始后独立房间场景没有关闭大门。")
		return

	main._spawn_loot(&"silver", 1, main.player.global_position + Vector2(160.0, 0.0))
	if main._coins.is_empty() or main._coins[-1].get_node_or_null("VisualRoot/Sprite2D") == null:
		_fail("钱币没有作为独立场景生成。")
		return
	var pickup = main._coins[-1]
	var pickup_position: Vector2 = pickup.global_position
	var delay_before: float = float(pickup.attraction_delay)
	paused = true
	await create_timer(0.25, true).timeout
	if not pickup.global_position.is_equal_approx(pickup_position) or not is_equal_approx(float(pickup.attraction_delay), delay_before):
		_fail("暂停后独立钱币场景仍在移动或计时。")
		return
	if audio.can_process():
		_fail("暂停后音频管理器仍处于处理状态。")
		return
	paused = false
	main._collect_remaining_coins()

	if bridge.submit_native_classification_json("not-json"):
		_fail("无效 Android 分类 JSON 没有被拒绝。")
		return
	main._show_accessibility_menu()
	var headset_option_index: int = main._accessibility_menu.OPTIONS.find(&"headset_device")
	if headset_option_index < 0:
		_fail("无障碍设置中缺少耳机设备入口。")
		return
	main._accessibility_menu._selected_index = headset_option_index
	main._accessibility_menu.confirm_selection()
	if not paused or not main._headset_device_menu.visible or main._accessibility_menu.visible:
		_fail("耳机设备页没有在保持游戏暂停时正确打开。")
		return
	if main._headset_device_menu._options.is_empty():
		_fail("耳机设备页没有生成扫描、连接或返回操作。")
		return
	main._headset_device_menu.close_menu()
	if not paused or not main._accessibility_menu.visible:
		_fail("关闭耳机设备页后没有回到暂停中的脑电设置。")
		return
	main._accessibility_menu.close_menu()
	main._hide_pause_menu()

	print("STAGE5_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE5_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
