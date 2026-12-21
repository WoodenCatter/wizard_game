extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var poisoner_scene := load("res://scenes/entities/poisoner_enemy.tscn") as PackedScene
	var poison_pool_scene := load("res://scenes/effects/poison_pool.tscn") as PackedScene
	var poison_bottle_scene := load("res://scenes/effects/poison_bottle_projectile.tscn") as PackedScene
	if main_scene == null or poisoner_scene == null or poison_pool_scene == null or poison_bottle_scene == null:
		_fail("毒师、毒圈或主场景无法加载。")
		return

	var main := main_scene.instantiate()
	root.add_child(main)
	await process_frame
	if main._normal_enemy_scene_for_room(2, 3) != main.POISONER_ENEMY_SCENE:
		_fail("毒师没有按新顺序加入第2房怪物池。")
		return
	if not is_equal_approx(PoisonerEnemy.POISON_TICK_INTERVAL, 0.5):
		_fail("毒池没有按每0.5秒一次的频率结算伤害。")
		return

	var poisoner := poisoner_scene.instantiate() as PoisonerEnemy
	main.add_child(poisoner)
	poisoner.configure(main.player, main.room_rect, 2, true, main.DEFAULT_ENEMY_ARCHETYPE)
	poisoner.set_room_environment(main.room_visual)
	poisoner.global_position = main.player.global_position + Vector2(260.0, 0.0)
	poisoner._attack_timer = 99.0
	if not poisoner.is_elite:
		_fail("毒师没有正确配置为精英怪。")
		return
	poisoner._throw_bottle(Vector2.LEFT)
	var bottle_count := 0
	var landing_positions: Array[Vector2] = []
	for effect in get_nodes_in_group("combat_effects"):
		if effect is PoisonBottleProjectile:
			bottle_count += 1
			landing_positions.append((effect as PoisonBottleProjectile).landing_position)
	if bottle_count < PoisonerEnemy.ELITE_BOTTLE_COUNT_RANGE.x or bottle_count > PoisonerEnemy.ELITE_BOTTLE_COUNT_RANGE.y:
		_fail("精英毒师一次攻击没有投掷3至5个毒瓶。")
		return
	for first_index in range(landing_positions.size()):
		for second_index in range(first_index + 1, landing_positions.size()):
			if landing_positions[first_index].distance_to(landing_positions[second_index]) < PoisonerEnemy.POISON_RADIUS * 1.5:
				_fail("精英毒师同一轮毒瓶落点仍存在大范围重叠。")
				return
	await create_timer(PoisonerEnemy.BOTTLE_FLIGHT_DURATION + 0.08, false).timeout
	for effect in get_nodes_in_group("poison_bottle_projectiles"):
		if is_instance_valid(effect):
			_fail("毒瓶落地后仍残留了静态瓶子节点。")
			return
	var landed_pools := get_nodes_in_group("poison_pools")
	if landed_pools.is_empty():
		_fail("毒瓶飞行约1秒后没有生成毒圈。")
		return
	for pool in landed_pools:
		pool.queue_free()
	await process_frame

	main.player.global_position = main.room_rect.get_center()
	main.player.health = main.player.max_health
	main.player._periodic_damage_cooldowns.clear()
	var pool_a := poison_pool_scene.instantiate() as PoisonPool
	var pool_b := poison_pool_scene.instantiate() as PoisonPool
	main.add_child(pool_a)
	main.add_child(pool_b)
	pool_a.configure(main.player.global_position, 62.0, 6.0, 1.25, PoisonerEnemy.POISON_TICK_INTERVAL, main.player)
	pool_b.configure(main.player.global_position, 62.0, 6.0, 1.25, PoisonerEnemy.POISON_TICK_INTERVAL, main.player)
	var poison_sprite := pool_a.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if poison_sprite == null or poison_sprite.sprite_frames.get_frame_count(&"active") != 6:
		_fail("毒圈active动画没有正确接入6帧。")
		return
	var health_before: float = main.player.health
	pool_a._process(0.2)
	pool_b._process(0.2)
	if not is_equal_approx(health_before - main.player.health, 1.25):
		_fail("两个重叠毒圈在同一伤害节拍内发生了叠加扣血。")
		return

	var orphan_bottle := poison_bottle_scene.instantiate() as PoisonBottleProjectile
	main.add_child(orphan_bottle)
	var orphan_sprite := orphan_bottle.get_node_or_null("Bottle") as Sprite2D
	if orphan_sprite == null or orphan_sprite.visible:
		_fail("未配置的毒瓶场景会在世界原点显示贴图。")
		return
	await process_frame
	await process_frame
	if is_instance_valid(orphan_bottle):
		_fail("未完成配置的毒瓶实例没有自动清理。")
		return

	print("STAGE12_POISONER_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE12_POISONER_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
