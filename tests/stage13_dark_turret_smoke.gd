extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var turret_scene := load("res://scenes/entities/dark_turret_enemy.tscn") as PackedScene
	if main_scene == null or turret_scene == null:
		_fail("黑暗炮台或主场景无法加载。")
		return

	var main := main_scene.instantiate()
	root.add_child(main)
	await process_frame
	if main._normal_enemy_scene_for_room(1, 0) != main.ENEMY_SCENE or main._normal_enemy_scene_for_room(1, 1) != main.SKELETON_ARCHER_ENEMY_SCENE:
		_fail("第1房没有按血怪、弓箭手的顺序生成。")
		return
	if main._normal_enemy_scene_for_room(2, 2) != main.MAGMA_ENEMY_SCENE or main._normal_enemy_scene_for_room(2, 3) != main.POISONER_ENEMY_SCENE:
		_fail("第2房没有累计加入岩浆怪、毒师。")
		return
	if main._normal_enemy_scene_for_room(3, 4) != main.DARK_MAGE_ENEMY_SCENE or main._normal_enemy_scene_for_room(3, 5) != main.DARK_TURRET_ENEMY_SCENE:
		_fail("第3房没有继续累计加入黑暗魔法师、炮台。")
		return

	var turret := turret_scene.instantiate() as DarkTurretEnemy
	main.add_child(turret)
	turret.configure(main.player, main.room_rect, 3, true, main.DEFAULT_ENEMY_ARCHETYPE)
	turret.set_room_environment(main.room_visual)
	turret.global_position = main.room_rect.get_center() + Vector2(180.0, 120.0)
	var fixed_position := turret.global_position
	var expected_health: float = main.DEFAULT_ENEMY_ARCHETYPE.health_for_room(3, true) * 1.5
	if not turret.is_elite or not is_equal_approx(turret.max_health, expected_health) or not is_zero_approx(turret.move_speed):
		_fail("精英黑暗炮台的精英状态、三倍生命或固定属性不正确。")
		return
	var turret_sprite := turret.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if turret_sprite == null or turret_sprite.sprite_frames.get_frame_count(&"attack") != 8:
		_fail("黑暗炮台attack动画没有正确接入8帧。")
		return

	turret._attack_timer = 0.0
	turret._physics_process(0.01)
	var projectiles := get_nodes_in_group("enemy_projectiles")
	if projectiles.size() != 1:
		_fail("精英黑暗炮台没有改为高频单发圆球。")
		return
	var center_orb := projectiles[0] as EnemyProjectile
	if center_orb == null or center_orb.kind != EnemyProjectile.Kind.ORB or center_orb.direction.distance_to(Vector2.UP) > 0.01:
		_fail("精英黑暗炮台的单发子弹没有复用黑暗魔法师圆球并朝上发射。")
		return
	if not is_equal_approx(turret._attack_timer, DarkTurretEnemy.ELITE_FIRE_INTERVAL) or turret._attack_timer >= DarkTurretEnemy.FIRE_INTERVAL:
		_fail("精英黑暗炮台的单发频率没有快于普通炮台。")
		return
	if turret.global_position != fixed_position:
		_fail("黑暗炮台在攻击过程中发生了移动。")
		return

	turret._attack_timer = 0.0
	turret._physics_process(0.01)
	projectiles = get_nodes_in_group("enemy_projectiles")
	if projectiles.size() != 2:
		_fail("精英黑暗炮台第二个高频发射节拍没有继续单发。")
		return
	var second_center_orb := projectiles[1] as EnemyProjectile
	if second_center_orb.direction.distance_to(Vector2(1.0, -1.0).normalized()) > 0.01 or turret_sprite.frame != 1:
		_fail("黑暗炮台的炮口和发射方向没有顺时针转动。")
		return

	print("STAGE13_DARK_TURRET_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE13_DARK_TURRET_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
