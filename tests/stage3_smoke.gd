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
	if main.enemies.size() != 4:
		_fail("第一房应有3只普通怪和1只额外精英怪。")
		return

	var elite = null
	for enemy in main.enemies:
		if enemy.is_elite:
			elite = enemy
			break
	if elite == null:
		_fail("房间中找不到精英怪。")
		return
	if elite.max_health != 45.0 or elite.contact_damage != 3.0:
		_fail("第一房精英怪的生命或伤害不是普通怪的3倍。")
		return
	elite.take_damage(1.0, true)
	var damage_numbers := get_nodes_in_group("damage_numbers")
	if damage_numbers.is_empty() or not damage_numbers[-1]._is_critical or not damage_numbers[-1]._text.begins_with("暴击"):
		_fail("暴击伤害没有生成对应的放大漂浮数字。")
		return

	for enemy in main.enemies.duplicate():
		enemy.take_damage(99999.0)
	if not main.room_cleared or main.chest.locked:
		_fail("清场后大门/宝箱解锁状态不正确。")
		return

	main.player.global_position = main.chest.global_position
	main._interact()
	if not main.chest.opened:
		_fail("咬牙交互没有打开已解锁的宝箱。")
		return
	var currency_types := {}
	for pickup in main._coins:
		currency_types[String(pickup.currency)] = true
	if not currency_types.has("silver") or not currency_types.has("gold") or not currency_types.has("diamond"):
		_fail("精英怪与宝箱没有产生完整的三种货币。")
		return

	main._collect_remaining_coins()
	if state.get_currency(&"silver") < 11:
		_fail("银币奖励低于精英和宝箱的最低值。")
		return
	if state.get_currency(&"gold") < 3:
		_fail("金币奖励低于精英和宝箱的最低值。")
		return
	if state.get_currency(&"diamond") < 10:
		_fail("精英怪钻石奖励低于最低值。")
		return

	print("STAGE3_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE3_SMOKE_TEST_FAILED: %s" % message)
	quit(1)
