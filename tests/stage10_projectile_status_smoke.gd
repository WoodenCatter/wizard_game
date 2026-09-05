extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	main._force_next_elite = false
	main._enter_combat_room(4)
	await process_frame

	var blood: GrayboxEnemy = main.enemies[0]
	main.player.restore_full_health()
	main.player.global_position = main.room_rect.get_center()
	blood.global_position = main.player.global_position + Vector2(44.0, 0.0)
	blood._attack_timer = 0.0
	var health_before: float = main.player.health
	blood._physics_process(0.016)
	if main.player.health >= health_before:
		_fail("血怪在碰撞体允许的最近距离仍未攻击。")
		return

	blood.apply_burn(3.0, 2.0)
	blood.apply_frost(0.7, 2.0)
	var status_visual: Node = blood.get_node_or_null("StatusEffectVisual")
	var burn_visual: AnimatedSprite2D = status_visual.get_node_or_null("VisualRoot/Burn") as AnimatedSprite2D
	var frost_visual: AnimatedSprite2D = status_visual.get_node_or_null("VisualRoot/Frost") as AnimatedSprite2D
	if burn_visual == null or frost_visual == null or not burn_visual.visible or not frost_visual.visible:
		_fail("灼烧火苗或寒冰晶体动画没有显示在怪物脚下。")
		return

	main.room_obstacles.clear()
	var no_obstacles: Array[Rect2] = []
	main.room_visual.configure(main.room_rect, false, true, no_obstacles)
	var archer: SkeletonArcherEnemy = main.enemies[1]
	archer.global_position = main.room_rect.get_center() - Vector2(320.0, 0.0)
	archer._begin_telegraph(Vector2.RIGHT)
	var trace: Dictionary = main.room_visual.raycast_environment(
		archer.global_position,
		Vector2.RIGHT,
		main.room_rect.size.length() * 2.0,
		7.0
	)
	var expected_end: Vector2 = Vector2(trace.get("position", archer.global_position))
	if not archer.locked_trajectory_end.is_equal_approx(expected_end):
		_fail("骷髅弓箭手的预警线没有延伸到墙面。")
		return

	var projectile_scene: PackedScene = load("res://scenes/effects/enemy_projectile.tscn")
	var projectile := projectile_scene.instantiate() as EnemyProjectile
	main.add_child(projectile)
	main.player.global_position = main.room_rect.get_center() + Vector2(320.0, 260.0)
	var projectile_start: Vector2 = main.room_rect.get_center()
	projectile.configure(
		EnemyProjectile.Kind.ARROW,
		projectile_start,
		Vector2.UP,
		300.0,
		1.0,
		main.room_rect,
		main.player,
		50.0,
		Color.WHITE,
		main.room_visual
	)
	if projectile.max_distance <= 50.0:
		_fail("箭矢仍使用旧的固定飞行距离，而没有按墙面计算。")
		return
	projectile._physics_process(0.20)
	if projectile.is_queued_for_deletion():
		_fail("箭矢飞过旧距离上限后提前消失。")
		return
	projectile._physics_process(10.0)
	if not projectile.is_queued_for_deletion():
		_fail("箭矢撞到墙面后没有消失。")
		return

	print("STAGE10_PROJECTILE_STATUS_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE10_PROJECTILE_STATUS_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
