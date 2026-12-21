extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var projectile_scene := load("res://scenes/effects/player_weapon_projectile.tscn") as PackedScene
	var catalog := root.get_node_or_null("WeaponCatalog")
	if main_scene == null or projectile_scene == null or catalog == null:
		_fail("主场景、玩家飞行物场景或法杖目录无法加载。")
		return

	var main := main_scene.instantiate()
	root.add_child(main)
	await process_frame
	main._enter_combat_room(4)
	main.player.global_position = main.room_rect.get_center()
	var player_sprite := main.player.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	player_sprite.flip_h = false
	main.player._update_weapon_attachment()
	var raw_tip: Vector2 = main.player.get_staff_tip_global_position()
	# 史莱姆的法杖插在身体左上方，法杖尖端主要位于角色上方。墙体放在
	# 尖端外侧，避免旧测试用的右侧竖墙反而覆盖玩家本体。
	var blocking_wall := Rect2(raw_tip + Vector2(-70.0, -67.0), Vector2(140.0, 70.0))
	var test_obstacles: Array[Rect2] = [blocking_wall]
	main.room_obstacles = test_obstacles
	main.room_visual.configure(main.room_rect, false, true, main.room_obstacles)

	var safe_origin: Vector2 = main._get_safe_player_attack_origin()
	if blocking_wall.grow(1.0).has_point(safe_origin):
		_fail("贴墙时玩家攻击起点仍然位于墙体内部。")
		return
	var blocked_target := main.enemies[0] as GrayboxEnemy
	blocked_target.global_position = Vector2(raw_tip.x, blocking_wall.position.y - 80.0)
	if main._has_line_of_sight(safe_origin, blocked_target.global_position):
		_fail("墙体另一侧的敌人仍会被自动攻击锁定。")
		return

	main._equip_weapon(catalog.make_weapon(&"scatter", &"C"), false)
	main._fire_scatter(blocked_target)
	var player_projectiles := get_nodes_in_group("player_projectiles")
	if player_projectiles.is_empty():
		_fail("贴墙飞行物测试没有生成子弹。")
		return
	for projectile_node in player_projectiles:
		var projectile := projectile_node as PlayerWeaponProjectile
		if projectile == null or blocking_wall.has_point(projectile.global_position):
			_fail("玩家子弹直接出生在墙体内部。")
			return
		projectile._physics_process(0.25)
		if not projectile._impacting:
			_fail("贴墙发射的子弹没有撞墙停止。")
			return
	if blocked_target.health < blocked_target.max_health:
		_fail("玩家子弹穿墙伤害了另一侧敌人。")
		return

	print("STAGE14_BOUNDARY_WEAPON_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE14_BOUNDARY_WEAPON_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
