extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state := root.get_node_or_null("GameState")
	if state == null:
		_fail("GameState自动加载失败。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame

	main._force_next_chest = true
	main._force_next_elite = true
	main._enter_combat_room(1)
	if not main._room_has_chest or not main._room_has_elite:
		_fail("下一房间强制事件没有生效。")
		return
	if not is_instance_valid(main.chest) or not main.chest.locked:
		_fail("宝箱未生成或战斗开始时没有锁定。")
		return
	if main.enemies.size() != 3:
		_fail("第一波应先生成3只普通怪，精英怪只能在最后一波出现。")
		return

	while main._current_wave < main._total_waves:
		for wave_enemy in main.enemies.duplicate():
			wave_enemy.take_damage(99999.0)
		if not main._wave_transitioning or main._spawn_markers.is_empty():
			_fail("波次结束后没有生成下一波预警标记。")
			return
		main._update_wave_sequence(main.WAVE_TELEGRAPH_DURATION + 0.01)
		if main.enemies.is_empty():
			_fail("预警结束后没有生成下一波怪物。")
			return

	var elite = null
	for enemy in main.enemies:
		if enemy.is_elite:
			elite = enemy
			break
	if elite == null:
		_fail("最后一波中找不到强制生成的精英怪。")
		return
	var normal_reference := load(elite.scene_file_path).instantiate() as GrayboxEnemy
	main.add_child(normal_reference)
	normal_reference.configure(main.player, main.room_rect, 1, false, main.DEFAULT_ENEMY_ARCHETYPE)
	if not is_equal_approx(elite.max_health, normal_reference.max_health * 3.0) or not is_equal_approx(elite.contact_damage, normal_reference.contact_damage * 3.0):
		_fail("第一房精英怪的生命或伤害不是普通怪的3倍。")
		return
	normal_reference.queue_free()
	elite.take_damage(1.0, true)
	var damage_numbers := get_nodes_in_group("damage_numbers")
	if damage_numbers.is_empty() or not damage_numbers[-1]._is_critical or not damage_numbers[-1]._text.begins_with("暴击"):
		_fail("暴击伤害没有生成对应的放大漂浮数字。")
		return

	for enemy in main.enemies.duplicate():
		enemy.take_damage(99999.0)
	if not main.room_cleared or main.chest.locked or not is_instance_valid(main.portal):
		_fail("最后一波清场后宝箱或传送门没有解锁。")
		return

	main._force_chest_loot = true
	main.player.global_position = main.chest.global_position
	main._interact()
	if not main.chest.opened:
		_fail("咬牙交互没有打开已解锁的宝箱。")
		return
	var currency_types := {}
	for pickup in main._coins:
		currency_types[String(pickup.currency)] = true
		var pickup_sprite := pickup.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		var pickup_frame: AtlasTexture
		if pickup_sprite != null:
			pickup_frame = pickup_sprite.texture as AtlasTexture
		if pickup_frame == null or pickup_frame.atlas.resource_path != "res://assets/props/currency_pickups_sheet.png":
			_fail("三种货币中有掉落物没有使用新绘制的货币图集。")
			return
		if pickup_sprite.scale.x > 0.056:
			_fail("货币贴图没有按要求缩小。")
			return
	if not currency_types.has("silver") or not currency_types.has("gold") or not currency_types.has("diamond"):
		_fail("精英怪与宝箱没有产生完整的三种货币。")
		return

	main._collect_remaining_coins()
	if state.get_currency(&"silver") < 11:
		_fail("银币奖励低于精英和宝箱的最低值。")
		return
	if state.get_currency(&"gold") < 2:
		_fail("金币奖励低于精英和宝箱的最低值。")
		return
	if state.get_currency(&"diamond") < 2:
		_fail("精英怪钻石奖励低于最低值。")
		return

	print("STAGE3_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE3_SMOKE_TEST_FAILED: %s" % message)
	quit(1)
