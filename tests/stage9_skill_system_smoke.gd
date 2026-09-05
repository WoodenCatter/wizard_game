extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state = root.get_node_or_null("GameState")
	if state == null:
		_fail("GameState自动加载失败。")
		return
	state.reset_save_data()
	state._merge_known_values({
		"skills": {
			"skill_1": {"unlocked": true, "level": 4},
			"skill_2": {"unlocked": true, "level": 7},
			"skill_3": {"unlocked": true, "level": 3},
		},
		"loadout": {"left": "skill_2", "right": "skill_3"},
	})
	state._repair_loadout()
	if state.get_upgrade_level(&"skill_1") != 4 or state.get_upgrade_level(&"skill_3") != 3 or state.get_equipped_skill(&"left") != &"skill_1":
		_fail("旧存档没有保留两个旧技能等级，或旧护盾槽位没有自动修复。")
		return
	state.reset_save_data()
	if state.SKILL_IDS.size() != 6 or &"skill_2" in state.SKILL_IDS:
		_fail("新技能列表不是六个，或旧护盾技能仍然存在。")
		return
	if state.skill_display_name(&"skill_1") != "闪电" or state.skill_display_name(&"skill_3") != "狂暴":
		_fail("两个保留技能没有完成改名。")
		return
	if not state.is_skill_unlocked(&"skill_1") or not state.is_skill_unlocked(&"skill_3"):
		_fail("闪电或狂暴没有保持初始解锁。")
		return
	for new_skill in [&"skill_bloodlust", &"skill_companion", &"skill_teleport", &"skill_harden"]:
		if state.is_skill_unlocked(StringName(new_skill)):
			_fail("新增技能应该默认锁定。")
			return

	state.add_currency(&"diamond", 400)
	state.add_currency(&"gold", 1000)
	for skill_id in state.SKILL_IDS:
		var typed_skill_id := StringName(skill_id)
		if not state.is_skill_unlocked(typed_skill_id):
			if not bool(state.unlock_skill(typed_skill_id).get("success", false)):
				_fail("新增技能无法使用100钻石解锁。")
				return
		for _level in range(10):
			if not bool(state.purchase_upgrade(typed_skill_id).get("success", false)):
				_fail("技能在达到10级前升级失败：%s" % String(typed_skill_id))
				return
		if not state.is_upgrade_capped(typed_skill_id) or bool(state.purchase_upgrade(typed_skill_id).get("success", false)):
			_fail("技能没有在10级封顶：%s" % String(typed_skill_id))
			return
	if not is_equal_approx(state.get_bloodlust_heal_fraction(), 0.08):
		_fail("满级嗜血不是每次击杀恢复8%最大生命。")
		return
	if not is_equal_approx(state.get_companion_max_health(), 25.0) or not is_equal_approx(state.get_companion_damage(), 20.0):
		_fail("满级仆从生命或伤害数值不正确。")
		return
	if not is_equal_approx(state.get_skill_three_duration(), 16.0):
		_fail("满级狂暴持续时间不是16秒。")
		return
	if not is_equal_approx(state.get_teleport_cooldown(), 8.0) or not is_equal_approx(state.get_harden_shield_health(), 20.0):
		_fail("满级瞬移冷却或硬化临时生命不正确。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	if main._workbench_menu.OPTIONS.has(&"skill_1") or not main._skill_terminal_menu.OPTIONS.has(&"skill_harden"):
		_fail("技能仍可在工作台升级，或初始房间技能装置缺少技能。")
		return
	if main._skill_terminal_menu.OPTIONS[0] != &"slot_left" or main._skill_terminal_menu.OPTIONS[1] != &"slot_right":
		_fail("星术法阵没有把左右技能配置放在最前面。")
		return
	if main._workbench_position().distance_to(main._skill_terminal_position()) <= main.INTERACTION_DISTANCE * 2.0:
		_fail("工作台和技能装置距离过近，无法可靠选择。")
		return
	main.player.global_position = main._skill_terminal_position()
	main._interact()
	if not main._skill_terminal_menu.visible:
		_fail("靠近技能装置咬牙后没有打开独立菜单。")
		return
	main._skill_terminal_menu.close_menu()

	main._run_seed = 99173
	main._enter_combat_room(1)
	for enemy in main.enemies:
		enemy.max_health = 10000.0
		enemy.health = 10000.0

	main.player.take_damage(5.0)
	var health_before_kill: float = main.player.health
	main._cast_bloodlust()
	var bloodlust_ring := main.player.get_node_or_null("BuffVisuals/BloodlustRing") as Sprite2D
	if bloodlust_ring == null or not bloodlust_ring.visible:
		_fail("嗜血生效时角色脚下没有显示对应法环。")
		return
	var bloodlust_target: GrayboxEnemy = main.enemies[0]
	bloodlust_target.health = 1.0
	bloodlust_target.take_damage(1.0)
	if not is_equal_approx(main.player.health, minf(main.player.max_health, health_before_kill + main.player.max_health * 0.08)):
		_fail("满级嗜血击杀敌人后没有恢复8%最大生命。")
		return

	main._cast_skill_three()
	if not is_equal_approx(main.player.attack_speed_multiplier, 2.0) or not is_equal_approx(main._skill_three_active, 16.0):
		_fail("满级狂暴没有使攻击速度翻倍16秒。")
		return
	var frenzy_ring := main.player.get_node_or_null("BuffVisuals/FrenzyRing") as Sprite2D
	if frenzy_ring == null or not frenzy_ring.visible:
		_fail("狂暴生效时角色脚下没有显示对应法环。")
		return

	main._cast_companion()
	if not is_instance_valid(main.skill_companion):
		_fail("仆从技能没有召唤单位。")
		return
	var companion: SkillCompanion = main.skill_companion
	if not is_equal_approx(companion.max_health, 25.0) or not is_equal_approx(companion.damage, 20.0):
		_fail("召唤出的仆从没有应用技能等级属性。")
		return
	if companion.ATTACK_INTERVAL > 1.5 or companion.RETREAT_DURATION >= 0.6:
		_fail("仆从的攻击冷却或砍击后撤退时间仍然过长。")
		return
	var companion_sprite := companion.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	if companion_sprite == null or companion_sprite.sprite_frames == null:
		_fail("仆从没有接入AnimatedSprite2D动画。")
		return
	for companion_animation in [&"idle", &"walk", &"attack", &"death"]:
		if companion_sprite.sprite_frames.get_frame_count(companion_animation) != 4:
			_fail("仆从的%s动画没有正确切分为4帧。" % String(companion_animation))
			return
	var companion_frame := companion_sprite.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture
	if companion_frame == null or companion_frame.atlas.resource_path != "res://assets/characters/companion/knight_companion_sheet.png":
		_fail("仆从没有使用新绘制的骑士动画图集。")
		return
	var combat_target: GrayboxEnemy = main.enemies[0]
	combat_target.health = 100.0
	companion.global_position = combat_target.global_position - Vector2(40.0, 0.0)
	companion._attack_timer = 0.0
	companion._physics_process(0.016)
	if not is_equal_approx(combat_target.health, 80.0) or companion._retreat_timer <= 0.0:
		_fail("仆从没有砍击后进入撤退阶段。")
		return
	if companion_sprite.animation != &"attack":
		_fail("仆从砍中怪物时没有播放攻击动画。")
		return
	var navigation_scene: PackedScene = load("res://scenes/world/graybox_room.tscn")
	var navigation_room := navigation_scene.instantiate() as GrayboxRoomVisual
	root.add_child(navigation_room)
	var navigation_bounds := Rect2(0.0, 0.0, 600.0, 600.0)
	navigation_room.configure(navigation_bounds, false, true, [Rect2(260.0, 100.0, 80.0, 400.0)])
	var planned_route := navigation_room.build_obstacle_bypass_route(Vector2(200.0, 300.0), Vector2(500.0, 300.0), 25.0)
	if planned_route.size() != 2:
		_fail("单块墙壁没有生成两个稳定的墙角绕行点。")
		return
	companion.room_bounds = navigation_bounds
	companion.room_environment = navigation_room
	companion.global_position = Vector2(200.0, 300.0)
	var navigation_target := Vector2(500.0, 300.0)
	var companion_previous_direction := Vector2.ZERO
	var companion_reversals := 0
	for _step in range(180):
		var step_direction := companion._steered(navigation_target - companion.global_position)
		if not companion_previous_direction.is_zero_approx() and step_direction.dot(companion_previous_direction) < -0.25:
			companion_reversals += 1
		companion.global_position += step_direction * 6.0
		companion_previous_direction = step_direction
		if companion.global_position.distance_to(navigation_target) <= 28.0:
			break
	if companion.global_position.distance_to(navigation_target) > 32.0 or companion_reversals > 1:
		_fail("仆从没有沿锁定墙角路线绕过墙壁，或途中仍高频反向。")
		return
	combat_target.room_bounds = navigation_bounds
	combat_target.set_room_environment(navigation_room)
	combat_target.global_position = Vector2(200.0, 300.0)
	var enemy_previous_direction := Vector2.ZERO
	var enemy_reversals := 0
	for _step in range(180):
		# 岩浆怪与远程怪会传入单位方向，这里专门覆盖该调用方式。
		var step_direction := combat_target._steer_around_obstacles(Vector2.RIGHT, 27.0, 100.0)
		if not enemy_previous_direction.is_zero_approx() and step_direction.dot(enemy_previous_direction) < -0.25:
			enemy_reversals += 1
		combat_target.global_position += step_direction * 6.0
		enemy_previous_direction = step_direction
		if combat_target.global_position.x >= 390.0:
			break
	if combat_target.global_position.x < 390.0 or enemy_reversals > 1:
		_fail("怪物使用单位追击方向时没有绕过墙壁，或途中仍高频反向。")
		return
	combat_target.room_bounds = main.room_rect
	combat_target.set_room_environment(main.room_visual)
	companion.update_room_context(main.room_rect, main.room_visual)
	navigation_room.queue_free()
	# 第一房现在混合血怪与弓箭手；接触伤害必须明确使用近战血怪验证。
	for candidate in main.enemies:
		if candidate.scene_file_path == candidate.BLOOD_ENEMY_SCENE_PATH:
			combat_target = candidate
			break
	combat_target.global_position = companion.global_position + Vector2(20.0, 0.0)
	main.player.global_position = companion.global_position + Vector2(400.0, 0.0)
	main._update_enemy_combat_targets()
	if combat_target.target != companion:
		_fail("靠近仆从的怪物不会转而攻击仆从。")
		return
	var companion_health_before: float = companion.health
	combat_target._attack_timer = 0.0
	combat_target._physics_process(0.016)
	if companion.health >= companion_health_before:
		_fail("仆从无法受到怪物伤害。")
		return
	if companion_sprite.modulate.g >= 0.9:
		_fail("仆从受伤时没有显示红色受击反馈。")
		return
	main._skill_one_cooldown = 7.0
	main._bloodlust_cooldown = 9.0
	main._teleport_cooldown = 5.0
	main._harden_cooldown = 4.0
	main._harden_active = 3.0
	main.player.set_temporary_health(6.0)
	main._enter_combat_room(2)
	if is_instance_valid(main.skill_companion):
		_fail("仆从进入新房间后没有消失。")
		return
	if (
		main._skill_one_cooldown > 0.0
		or main._skill_three_cooldown > 0.0
		or main._skill_three_active > 0.0
		or main._bloodlust_cooldown > 0.0
		or main._bloodlust_active > 0.0
		or main._teleport_cooldown > 0.0
		or main._harden_cooldown > 0.0
		or main._harden_active > 0.0
		or main.player.temporary_health > 0.0
		or not is_equal_approx(main.player.attack_speed_multiplier, 1.0)
	):
		_fail("进入新战斗房间后技能冷却或上一房间的临时状态没有刷新。")
		return
	main._cast_companion()
	if not is_instance_valid(main.skill_companion):
		_fail("进入新房间后无法重新召唤仆从。")
		return
	companion = main.skill_companion
	companion_sprite = companion.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	companion.take_damage(9999.0)
	if is_instance_valid(main.skill_companion) or not is_equal_approx(main._companion_cooldown, main.COMPANION_COOLDOWN):
		_fail("仆从死亡后没有进入15秒召唤冷却。")
		return
	if companion_sprite.animation != &"death":
		_fail("仆从死亡时没有播放死亡动画。")
		return
	main._enter_combat_room(3)
	if main._companion_cooldown > 0.0:
		_fail("仆从死亡后的召唤冷却没有在进入新房间时刷新。")
		return

	for enemy in main.enemies:
		enemy.max_health = 10000.0
		enemy.health = 10000.0
	main.player.global_position = main.room_rect.get_center()
	var melee_enemy: GrayboxEnemy = main.enemies[0]
	melee_enemy.global_position = main.player.global_position + Vector2(50.0, 0.0)
	var projectile_scene: PackedScene = load("res://scenes/effects/enemy_projectile.tscn")
	var projectile := projectile_scene.instantiate() as EnemyProjectile
	main.add_child(projectile)
	projectile.configure(
		EnemyProjectile.Kind.ARROW,
		main.player.global_position - Vector2(360.0, 0.0),
		Vector2.RIGHT,
		760.0,
		1.0,
		main.room_rect,
		main.player,
		900.0,
		Color.WHITE,
		main.room_visual
	)
	var old_position: Vector2 = main.player.global_position
	main._cast_teleport()
	if main.player.global_position.is_equal_approx(old_position) or not is_equal_approx(main._teleport_cooldown, 8.0):
		_fail("满级瞬移没有移动玩家或冷却不是8秒。")
		return
	if not main.room_visual.is_point_clear(main.player.global_position, 34.0) or main.player.global_position.distance_to(melee_enemy.global_position) < 190.0:
		_fail("瞬移落点位于障碍物中或离近战怪过近。")
		return
	var trajectory_end := projectile.global_position + projectile.direction * 900.0
	var trajectory_point := Geometry2D.get_closest_point_to_segment(main.player.global_position, projectile.global_position, trajectory_end)
	if main.player.global_position.distance_to(trajectory_point) < 76.0:
		_fail("瞬移落点仍处于现有箭矢轨迹上。")
		return

	var harden_health_before: float = main.player.health
	main._cast_harden()
	if not is_equal_approx(main.player.temporary_health, 20.0):
		_fail("满级硬化没有获得20点临时生命。")
		return
	main.player.take_damage(7.0)
	if not is_equal_approx(main.player.health, harden_health_before) or not is_equal_approx(main.player.temporary_health, 13.0):
		_fail("伤害没有优先扣除硬化临时生命。")
		return
	main._update_timers(main.HARDEN_DURATION + 0.01)
	if main.player.temporary_health > 0.0 or not is_equal_approx(main._harden_cooldown, main.HARDEN_COOLDOWN):
		_fail("硬化到时后临时生命没有消失或未进入12秒冷却。")
		return

	var thunder_target: GrayboxEnemy = main.enemies[0]
	thunder_target.health = 100.0
	main._skill_one_cooldown = 0.0
	main._cast_skill_one()
	if not is_equal_approx(thunder_target.health, 55.0) or not is_equal_approx(main._skill_one_cooldown, 12.0):
		_fail("满级闪电伤害不是45点，或冷却不是12秒。")
		return
	main._bloodlust_active = 0.01
	main._update_timers(0.02)
	if not is_equal_approx(main._bloodlust_cooldown, 20.0):
		_fail("嗜血结束后的冷却不是20秒。")
		return

	print("STAGE9_SKILL_SYSTEM_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE9_SKILL_SYSTEM_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
