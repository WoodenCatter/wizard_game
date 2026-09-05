extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame

	if main._normal_enemy_scene_for_room(1, 0) != main.ENEMY_SCENE or main._normal_enemy_scene_for_room(1, 1) != main.SKELETON_ARCHER_ENEMY_SCENE:
		_fail("第1房没有按血怪、弓箭手组合生成。")
		return
	if main._normal_enemy_scene_for_room(2, 2) != main.MAGMA_ENEMY_SCENE or main._normal_enemy_scene_for_room(2, 3) != main.POISONER_ENEMY_SCENE:
		_fail("第2房没有在第1房组合后累计加入岩浆怪、毒师。")
		return
	if main._normal_enemy_scene_for_room(3, 4) != main.DARK_MAGE_ENEMY_SCENE or main._normal_enemy_scene_for_room(3, 5) != main.DARK_TURRET_ENEMY_SCENE:
		_fail("第3房没有继续累计加入黑暗魔法师、黑暗炮台。")
		return

	main._force_next_elite = false
	main._enter_combat_room(4)
	if main.enemies.size() < 4:
		_fail("第4房普通怪数量不足，无法组成四怪教学组合。")
		return
	var blood_monster := main.enemies[0] as GrayboxEnemy
	var archer := main.enemies[1] as SkeletonArcherEnemy
	var magma := main.enemies[2] as MagmaEnemy
	main._spawn_enemy(4, 6, false, main.room_rect.get_center() + Vector2(200.0, 120.0), 4)
	var dark_mage := main.enemies[-1] as DarkMageEnemy
	if blood_monster == null or dark_mage == null or archer == null or magma == null:
		_fail("第4房混合怪物池无法创建四种基础测试怪物。")
		return
	for enemy in [blood_monster, dark_mage, archer, magma]:
		var collision := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collision == null or collision.shape == null:
			_fail("新怪物缺少碰撞区域。")
			return
		var sprite := enemy.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
		if sprite == null or sprite.sprite_frames == null:
			_fail("新怪物缺少AnimatedSprite2D动画节点。")
			return
		for animation_name in [&"idle", &"walk", &"attack", &"death"]:
			if sprite.sprite_frames.get_frame_count(animation_name) != 4:
				_fail("新怪物的%s动画没有正确切分为4帧。" % String(animation_name))
				return

	main.player.restore_full_health()
	main.player.global_position = main.room_rect.get_center()
	# 44像素接近两者碰撞体实际可达到的最近距离；旧31像素攻击距离会在这里永远摸不到玩家。
	blood_monster.global_position = main.player.global_position + Vector2(44.0, 0.0)
	blood_monster._attack_timer = 0.0
	blood_monster._physics_process(0.016)
	var blood_sprite := blood_monster.get_node("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if blood_sprite.animation != &"attack":
		_fail("血怪造成接触伤害时没有播放扑击动画。")
		return
	blood_monster.global_position = main.room_rect.position + Vector2(90.0, 90.0)

	# 黑暗魔法师进入舒适距离后一次发射三颗、略快于当前玩家的直线圆球。
	main.player.global_position = main.room_rect.get_center()
	dark_mage.global_position = main.player.global_position + Vector2(300.0, 0.0)
	dark_mage._attack_timer = 0.0
	dark_mage._physics_process(0.016)
	var dark_mage_sprite := dark_mage.get_node("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if dark_mage_sprite.animation != &"attack":
		_fail("黑暗魔法师发射霰弹时没有播放攻击动画。")
		return
	var orbs: Array[EnemyProjectile] = []
	for projectile in get_nodes_in_group("enemy_projectiles"):
		if projectile is EnemyProjectile and projectile.kind == EnemyProjectile.Kind.ORB:
			orbs.append(projectile)
	if orbs.size() != 3:
		_fail("黑暗魔法师一次攻击没有产生三颗霰弹圆球。")
		return
	for orb in orbs:
		if not is_equal_approx(orb.speed, main.player.move_speed * 1.18):
			_fail("黑暗魔法师子弹速度没有略快于玩家。")
			return
		var orb_sprite := orb.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if orb_sprite == null or orb_sprite.animation != &"orb" or not orb_sprite.is_playing():
			_fail("黑暗魔法师子弹没有播放紫色能量动画。")
			return
	if is_equal_approx(orbs[0].direction.angle(), orbs[1].direction.angle()) or is_equal_approx(orbs[1].direction.angle(), orbs[2].direction.angle()):
		_fail("三颗霰弹没有形成不同角度。")
		return
	dark_mage.take_damage(0.1)
	dark_mage._physics_process(0.01)
	if dark_mage_sprite.animation != &"attack" or dark_mage_sprite.modulate.g >= 0.5:
		_fail("受击红闪错误地打断了黑暗魔法师的攻击动画。")
		return

	# 弓箭手先冻结轨迹；玩家在预警期移动不能改变已经确定的射箭方向。
	main.player.global_position = main.room_rect.get_center()
	archer.global_position = main.player.global_position - Vector2(320.0, 0.0)
	archer.attack_state = SkeletonArcherEnemy.AttackState.POSITIONING
	archer._state_timer = 0.0
	archer._physics_process(0.016)
	if archer.attack_state != SkeletonArcherEnemy.AttackState.TELEGRAPH:
		_fail("骷髅弓箭手到达攻击位置后没有进入感叹号预警。")
		return
	var archer_sprite := archer.get_node("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if archer_sprite.animation != &"attack":
		_fail("骷髅弓箭手进入瞄准预警时没有播放拉弓动画。")
		return
	var locked_direction := archer.locked_direction
	var locked_end := archer.locked_trajectory_end
	main.player.global_position = archer.global_position + Vector2(0.0, 320.0)
	archer._physics_process(0.5)
	if not archer.locked_direction.is_equal_approx(locked_direction) or not archer.locked_trajectory_end.is_equal_approx(locked_end):
		_fail("玩家移动后弓箭手已经锁定的轨迹发生了变化。")
		return
	archer._physics_process(0.51)
	var arrows: Array[EnemyProjectile] = []
	for projectile in get_nodes_in_group("enemy_projectiles"):
		if projectile is EnemyProjectile and projectile.kind == EnemyProjectile.Kind.ARROW:
			arrows.append(projectile)
	if arrows.size() != 1 or not arrows[0].direction.is_equal_approx(locked_direction):
		_fail("弓箭手没有在1秒后沿固定轨迹发射箭矢。")
		return
	var arrow_sprite := arrows[0].get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if arrow_sprite == null or arrow_sprite.animation != &"arrow" or not arrow_sprite.is_playing():
		_fail("弓箭手箭矢没有播放高速尾迹动画。")
		return
	if archer.attack_state != SkeletonArcherEnemy.AttackState.COOLDOWN:
		_fail("弓箭手射箭后没有进入冷却。")
		return

	# 岩浆怪近身后停止、预警、跳击造成范围伤害，再在冷却期移动徘徊。
	main.player.restore_full_health()
	main.player.global_position = main.room_rect.get_center()
	magma.global_position = main.player.global_position + Vector2(90.0, 0.0)
	magma.attack_state = MagmaEnemy.AttackState.CHASE
	magma._physics_process(0.016)
	if magma.attack_state != MagmaEnemy.AttackState.TELEGRAPH or not magma.velocity.is_zero_approx():
		_fail("岩浆怪靠近玩家后没有停下并进入感叹号预警。")
		return
	var magma_sprite := magma.get_node("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if magma_sprite.animation != &"attack":
		_fail("岩浆怪进入预警时没有播放蓄力跳击动画。")
		return
	var health_before_slam: float = main.player.health
	magma._physics_process(1.01)
	if main.player.health >= health_before_slam or magma.attack_state != MagmaEnemy.AttackState.COOLDOWN:
		_fail("岩浆怪预警结束后没有造成范围伤害并进入冷却。")
		return
	var found_slam_effect := false
	var slam_crop_is_complete := false
	for effect in get_nodes_in_group("combat_effects"):
		if effect is MagmaSlamEffect:
			var effect_sprite := effect.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
			found_slam_effect = effect_sprite != null and effect_sprite.animation == &"slam" and effect_sprite.is_playing()
			if found_slam_effect:
				var slam_frame := effect_sprite.sprite_frames.get_frame_texture(&"slam", 2) as AtlasTexture
				# 新版攻击图集已由用户重新对齐为规则4列×3行，完整圆环位于第三行单格内。
				slam_crop_is_complete = slam_frame != null and is_equal_approx(slam_frame.region.position.y, 724.0) and is_equal_approx(slam_frame.region.end.y, 1086.0)
	if not found_slam_effect:
		_fail("岩浆怪砸地时没有生成动画冲击圈。")
		return
	if not slam_crop_is_complete:
		_fail("岩浆怪冲击圈仍按规则行裁切，顶部火焰会缺失。")
		return
	magma._physics_process(0.2)
	if magma.velocity.is_zero_approx():
		_fail("岩浆怪冷却期间没有在玩家周围徘徊。")
		return

	# 冰冻应延长新怪物的前摇计时，为今后状态效果保持统一接口。
	magma.attack_state = MagmaEnemy.AttackState.TELEGRAPH
	magma._state_timer = 1.0
	magma.apply_frost(0.5, 2.0)
	magma._physics_process(0.5)
	if not is_equal_approx(magma._state_timer, 0.75):
		_fail("寒冰减速没有延长岩浆怪攻击前摇。")
		return

	# 投射物越过矩形房间墙壁后必须立刻销毁。
	var projectile_scene: PackedScene = load("res://scenes/effects/enemy_projectile.tscn")
	var wall_projectile := projectile_scene.instantiate() as EnemyProjectile
	main.add_child(wall_projectile)
	wall_projectile.configure(
		EnemyProjectile.Kind.ORB,
		Vector2(main.room_rect.end.x - 12.0, main.room_rect.get_center().y),
		Vector2.RIGHT,
		300.0,
		1.0,
		main.room_rect,
		main.player,
		720.0,
		Color.WHITE
	)
	wall_projectile._physics_process(0.1)
	if not wall_projectile.is_queued_for_deletion():
		_fail("敌方投射物撞到房间墙壁后没有消失。")
		return

	magma.take_damage(99999.0)
	if magma_sprite.animation != &"death" or magma_sprite.modulate != Color.WHITE:
		_fail("岩浆怪死亡时没有播放死亡动画，或受击红闪残留到了死亡过程。")
		return

	print("STAGE7_ENEMY_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE7_ENEMY_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
