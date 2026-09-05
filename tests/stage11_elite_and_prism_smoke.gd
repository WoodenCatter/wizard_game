extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var catalog := root.get_node_or_null("WeaponCatalog")
	if catalog == null:
		_fail("法杖目录自动加载失败。")
		return
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	main._enter_combat_room(1)
	main.room_obstacles.clear()
	var no_obstacles: Array[Rect2] = []
	main.room_visual.configure(main.room_rect, false, true, no_obstacles)
	if main.enemies.size() < 2:
		_fail("棱镜多目标测试缺少敌人。")
		return
	main.player.global_position = main.room_rect.get_center() - Vector2(340.0, 0.0)
	var beam_start: Vector2 = main.player.get_staff_tip_global_position()
	var first_enemy: GrayboxEnemy = main.enemies[0]
	var second_enemy: GrayboxEnemy = main.enemies[1]
	first_enemy.max_health = 100.0
	first_enemy.health = 100.0
	second_enemy.max_health = 100.0
	second_enemy.health = 100.0
	first_enemy.global_position = beam_start + Vector2(190.0, 0.0)
	second_enemy.global_position = beam_start + Vector2(360.0, 0.0)
	for enemy_index in range(2, main.enemies.size()):
		main.enemies[enemy_index].global_position = beam_start + Vector2(260.0, 180.0 + 70.0 * enemy_index)
	main._equip_weapon(catalog.make_weapon(&"prism", &"C"), false)
	main._fire_piercing(first_enemy)
	if first_enemy.health >= 100.0 or second_enemy.health >= 100.0:
		_fail("棱镜光束没有伤害路径上的所有敌人。")
		return

	main._clear_enemies()
	await process_frame
	var dark_scene: PackedScene = load("res://scenes/entities/dark_mage_enemy.tscn")
	var elite_dark := dark_scene.instantiate() as DarkMageEnemy
	main.add_child(elite_dark)
	elite_dark.configure(main.player, main.room_rect, 4, true, main.DEFAULT_ENEMY_ARCHETYPE)
	elite_dark.set_room_environment(main.room_visual)
	elite_dark.global_position = main.room_rect.get_center()
	elite_dark.set_physics_process(false)
	elite_dark._fire_scatter(Vector2.RIGHT)
	var ring_orb_count := 0
	for projectile in get_nodes_in_group("enemy_projectiles"):
		if projectile is EnemyProjectile and projectile.kind == EnemyProjectile.Kind.ORB:
			ring_orb_count += 1
	if ring_orb_count != DarkMageEnemy.ELITE_RING_PROJECTILE_COUNT:
		_fail("精英黑暗法师没有发射完整的一圈12颗子弹。")
		return

	for projectile in get_nodes_in_group("enemy_projectiles"):
		projectile.queue_free()
	elite_dark.queue_free()
	await process_frame
	var archer_scene: PackedScene = load("res://scenes/entities/skeleton_archer_enemy.tscn")
	var elite_archer := archer_scene.instantiate() as SkeletonArcherEnemy
	main.add_child(elite_archer)
	var huge_bounds := Rect2(-5000.0, -5000.0, 10000.0, 10000.0)
	elite_archer.configure(main.player, huge_bounds, 4, true, main.DEFAULT_ENEMY_ARCHETYPE)
	elite_archer.global_position = Vector2.ZERO
	main.player.global_position = Vector2(0.0, 2000.0)
	elite_archer.locked_direction = Vector2.RIGHT
	elite_archer.set_physics_process(false)
	elite_archer._fire_locked_arrow()
	await create_timer(SkeletonArcherEnemy.ELITE_ARROW_INTERVAL * float(SkeletonArcherEnemy.ELITE_ARROW_COUNT - 1) + 0.35, false).timeout
	var elite_arrows: Array[EnemyProjectile] = []
	for projectile in get_nodes_in_group("enemy_projectiles"):
		if projectile is EnemyProjectile and projectile.kind == EnemyProjectile.Kind.ARROW:
			elite_arrows.append(projectile)
	if elite_arrows.size() != SkeletonArcherEnemy.ELITE_ARROW_COUNT:
		_fail("精英骷髅射手没有连续发射5支箭。")
		return
	for arrow in elite_arrows:
		if not is_equal_approx(arrow.speed, SkeletonArcherEnemy.ARROW_SPEED):
			_fail("精英骷髅箭速不应改变。")
			return
		if not is_equal_approx(arrow.damage, elite_archer.contact_damage / 3.0 * SkeletonArcherEnemy.ELITE_ARROW_DAMAGE_MULTIPLIER):
			_fail("精英骷髅单箭伤害不是普通箭的2倍。")
			return

	for projectile in get_nodes_in_group("enemy_projectiles"):
		projectile.queue_free()
	elite_archer.queue_free()
	await process_frame
	var magma_scene: PackedScene = load("res://scenes/entities/magma_enemy.tscn")
	var elite_magma := magma_scene.instantiate() as MagmaEnemy
	main.add_child(elite_magma)
	elite_magma.configure(main.player, main.room_rect, 4, true, main.DEFAULT_ENEMY_ARCHETYPE)
	elite_magma.set_room_environment(main.room_visual)
	elite_magma.global_position = main.room_rect.get_center()
	main.player.global_position = main.room_rect.position + Vector2(90.0, 90.0)
	elite_magma.set_physics_process(false)
	elite_magma._resolve_slam()
	var puddles := get_nodes_in_group("elite_lava_puddles")
	if puddles.size() != 1 or not puddles[0] is EliteLavaPuddle:
		_fail("精英岩浆怪攻击后没有留下岩浆地面。")
		return
	var puddle_sprite := puddles[0].get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if puddle_sprite == null or puddle_sprite.sprite_frames.get_frame_count(&"bubble") != 6:
		_fail("精英岩浆地面没有正确加载6帧动画。")
		return
	if not is_equal_approx((puddles[0] as EliteLavaPuddle).tick_interval, 0.5):
		_fail("精英岩浆池没有按每0.5秒一次的频率结算伤害。")
		return

	var projectile_scene: PackedScene = load("res://scenes/effects/enemy_projectile.tscn")
	var survivor := projectile_scene.instantiate() as EnemyProjectile
	main.add_child(survivor)
	survivor.configure(
		EnemyProjectile.Kind.ARROW,
		main.room_rect.get_center(),
		Vector2.RIGHT,
		300.0,
		1.0,
		main.room_rect,
		main.player,
		main.room_rect.size.length() * 2.0,
		Color.WHITE,
		main.room_visual
	)
	survivor.set_physics_process(false)
	main.enemies.clear()
	main.room_cleared = false
	main._wave_transitioning = false
	main._current_wave = 1
	main._total_waves = 2
	main._on_wave_finished()
	if survivor.is_queued_for_deletion():
		_fail("波次结束时仍然自动清除了在途箭矢。")
		return

	print("STAGE11_ELITE_AND_PRISM_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE11_ELITE_AND_PRISM_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
