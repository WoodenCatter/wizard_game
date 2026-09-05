extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state := root.get_node_or_null("GameState")
	var catalog := root.get_node_or_null("WeaponCatalog")
	if state == null or catalog == null:
		_fail("GameState或WeaponCatalog自动加载失败。")
		return
	state.reset_save_data()
	if not is_equal_approx(state.get_damage_multiplier(), 1.0):
		_fail("初始全局伤害倍率不是100%。")
		return
	state.add_currency(&"silver", 20000)
	for _index in range(80):
		var result: Dictionary = state.purchase_upgrade(&"damage_bonus")
		if not bool(result.get("success", false)):
			_fail("全局伤害升级在达到500%前失败。")
			return
	if not state.is_upgrade_capped(&"damage_bonus") or not is_equal_approx(state.get_damage_multiplier(), 5.0):
		_fail("全局伤害没有在500%封顶。")
		return
	if bool(state.purchase_upgrade(&"damage_bonus").get("success", false)):
		_fail("500%后仍能继续购买全局伤害。")
		return

	if catalog.WEAPON_IDS.size() != 7:
		_fail("首批法杖定义数量不正确。")
		return
	var texture_paths := {}
	for weapon_id in catalog.WEAPON_IDS:
		var visual_weapon: Dictionary = catalog.make_weapon(StringName(weapon_id), &"C")
		var texture_path := String(visual_weapon.get("texture_path", ""))
		var visual_texture := load(texture_path) as Texture2D
		if texture_path.is_empty() or visual_texture == null:
			_fail("法杖%s缺少独立图片资源。" % String(weapon_id))
			return
		texture_paths[texture_path] = true
	if texture_paths.size() != 7:
		_fail("七种法杖没有使用七张不同图片。")
		return
	var prism_b: Dictionary = catalog.make_weapon(&"prism", &"B")
	var familiar_s: Dictionary = catalog.make_weapon(&"familiar", &"S")
	if int(prism_b.get("bounces", -1)) != 1 or int(familiar_s.get("familiar_count", -1)) != 4:
		_fail("法杖稀有度专属数值不正确。")
		return
	if catalog.rarity_color(&"C") == catalog.rarity_color(&"B") or catalog.rarity_color(&"A") == catalog.rarity_color(&"S"):
		_fail("稀有度颜色没有区分。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main = scene.instantiate()
	root.add_child(main)
	await process_frame
	if StringName(main.current_weapon.get("id", &"")) != &"glintstone" or StringName(main.current_weapon.get("rarity", &"")) != &"C":
		_fail("出生时没有装备C级辉石法杖。")
		return
	if "辉石法杖 C" not in main._weapon_name_label.text:
		_fail("HUD没有显示当前法杖名称与稀有度。")
		return
	if not is_equal_approx(main._weapon_icon.rotation, -PI * 0.5) or not main._weapon_icon.texture is AtlasTexture:
		_fail("当前法杖HUD不是上方名称、下方横放法杖的布局。")
		return

	main._enter_combat_room(1)
	var frost_b: Dictionary = catalog.make_weapon(&"frost", &"B")
	var pickup: WeaponPickup = main._spawn_weapon_drop(&"normal", main.player.global_position + Vector2(50.0, 0.0), frost_b)
	if not is_equal_approx(pickup._sprite.rotation, PI * 0.5) or not pickup._sprite.texture is AtlasTexture:
		_fail("地面法杖没有横躺显示独立裁切图片。")
		return
	var pickup_display_height := maxf(pickup._sprite.texture.get_width(), pickup._sprite.texture.get_height()) * pickup._sprite.scale.x
	if not is_equal_approx(pickup_display_height, WeaponPickup.DISPLAY_HEIGHT):
		_fail("地面法杖没有缩小到与玩家手持法杖接近的尺寸。")
		return
	main.player.global_position = pickup.global_position
	main.room_cleared = false
	main._interact()
	if StringName(main.current_weapon.get("id", &"")) != &"glintstone":
		_fail("怪物未清完时仍然能够切换法杖。")
		return
	main.room_cleared = true
	pickup.can_swap = true
	main._interact()
	if StringName(main.current_weapon.get("id", &"")) != &"frost" or StringName(main.current_weapon.get("rarity", &"")) != &"B":
		_fail("清场后咬牙没有装备地面法杖。")
		return
	if StringName(pickup.weapon.get("id", &"")) != &"glintstone":
		_fail("换下的旧法杖没有留在地面。")
		return

	main._equip_weapon(familiar_s, false)
	if main._familiars.size() != 4:
		_fail("S级星灵法杖没有召唤四个星灵。")
		return
	var health_before_guard: float = main.player.health
	main.player.take_damage(3.0)
	if not is_equal_approx(main.player.health, health_before_guard) or main._familiars.size() != 3:
		_fail("星灵没有替玩家承受一次伤害，或承伤后没有消耗一个。")
		return
	main.room_cleared = false
	main._familiar_refresh_timer = 0.0
	main._update_familiars(0.016)
	if main._familiars.size() != 4 or not is_equal_approx(main._familiar_refresh_timer, main.FAMILIAR_REFRESH_INTERVAL):
		_fail("战斗中的星灵没有按20秒周期补满。")
		return
	var enemy: GrayboxEnemy = main.enemies[0]
	enemy.apply_frost(0.5, 2.0)
	if not is_equal_approx(enemy.get_action_speed_multiplier(), 0.5):
		_fail("寒冰减速没有同时影响敌人行动速度。")
		return

	# 逐一实际触发所有首批法杖，覆盖飞行霰弹、穿透反弹、陨星回调与星灵攻击。
	main._enter_combat_room(2)
	for combat_enemy in main.enemies:
		combat_enemy.max_health = 10000.0
		combat_enemy.health = 10000.0
	main.room_obstacles.clear()
	var no_obstacles: Array[Rect2] = []
	main.room_visual.configure(main.room_rect, false, true, no_obstacles)
	main.player.global_position = Vector2(main.room_rect.position.x + 150.0, main.room_rect.get_center().y)
	var attack_range: float = main._get_attack_range()
	var near_enemy: GrayboxEnemy = main.enemies[0]
	var far_enemy: GrayboxEnemy = main.enemies[1]
	near_enemy.global_position = main.player.global_position + Vector2(attack_range - 35.0, 0.0)
	far_enemy.global_position = main.player.global_position + Vector2(attack_range + 90.0, 0.0)
	for extra_index in range(2, main.enemies.size()):
		main.enemies[extra_index].global_position = main.player.global_position + Vector2(attack_range + 220.0, 120.0 * float(extra_index))
	main._equip_weapon(catalog.make_weapon(&"glintstone", &"C"), false)
	main._attack_timer = 0.0
	var near_health_before: float = near_enemy.health
	var far_health_before: float = far_enemy.health
	main._update_auto_attack(0.016)
	if near_enemy.health >= near_health_before or far_enemy.health < far_health_before:
		_fail("普通攻击没有只锁定视野攻击范围内的敌人。")
		return
	near_enemy.health = 100.0
	far_enemy.health = 100.0
	near_enemy.global_position = main.player.global_position + Vector2(120.0, 0.0)
	far_enemy.global_position = main.player.global_position + Vector2(attack_range + 90.0, 0.0)
	main._skill_one_cooldown = 0.0
	main._cast_skill_one()
	if not is_equal_approx(near_enemy.health, 85.0) or not is_equal_approx(far_enemy.health, 100.0):
		_fail("闪电没有只伤害视野攻击范围内的敌人。")
		return
	main._equip_weapon(catalog.make_weapon(&"scatter", &"A"), false)
	var scatter_health_before: float = near_enemy.health
	main._fire_scatter(near_enemy)
	var scatter_projectiles: Array[PlayerWeaponProjectile] = []
	for node in get_nodes_in_group("player_projectiles"):
		if node is PlayerWeaponProjectile:
			scatter_projectiles.append(node)
	if scatter_projectiles.size() != 5 or near_enemy.health < scatter_health_before:
		_fail("A级星砂霰杖没有生成5颗真实弹丸，或仍在发射瞬间直接结算伤害。")
		return
	for projectile in scatter_projectiles:
		projectile._physics_process(0.35)
	if near_enemy.health >= scatter_health_before:
		_fail("星砂弹丸飞过敌人后没有命中并结算伤害。")
		return
	var projectile_scene: PackedScene = load("res://scenes/effects/player_weapon_projectile.tscn")
	var long_flight := projectile_scene.instantiate() as PlayerWeaponProjectile
	main.add_child(long_flight)
	long_flight.configure(
		main.player.global_position,
		Vector2.UP,
		470.0,
		1.0,
		false,
		main.room_rect,
		main.room_visual
	)
	long_flight._physics_process(1.0)
	if long_flight._impacting:
		_fail("星砂弹丸仍在旧的短射程处提前消失，而不是继续飞向墙壁。")
		return
	main._skill_one_cooldown = 0.0
	for weapon_id in catalog.WEAPON_IDS:
		main._equip_weapon(catalog.make_weapon(StringName(weapon_id), &"A"), false)
		main._attack_timer = 0.0
		if StringName(weapon_id) == &"familiar":
			main._update_familiars(1.0)
		else:
			main._update_auto_attack(0.016)
		await process_frame
	await create_timer(0.78, false).timeout
	if get_nodes_in_group("combat_effects").is_empty():
		_fail("首批法杖没有生成任何攻击表现。")
		return

	var skill_enemy: GrayboxEnemy = main.enemies[0]
	skill_enemy.max_health = 100.0
	skill_enemy.health = 100.0
	skill_enemy.global_position = main.player.global_position + Vector2(120.0, 0.0)
	main._skill_one_cooldown = 0.0
	main._cast_skill_one()
	if not is_equal_approx(skill_enemy.health, 85.0):
		_fail("工作台500%法杖伤害错误地作用于闪电。")
		return

	if main.NORMAL_WEAPON_DROP_CHANCE != 0.02 or main.ELITE_WEAPON_DROP_CHANCE != 0.10 or main.CHEST_WEAPON_DROP_CHANCE != 0.20:
		_fail("法杖掉落概率与设计不一致。")
		return
	if main._workbench_menu.OPTIONS.has(&"attack_damage") or not main._workbench_menu.OPTIONS.has(&"damage_bonus") or main._workbench_menu.OPTIONS.has(&"skill_1"):
		_fail("工作台仍保留旧普通攻击/技能升级，或缺少法杖伤害升级。")
		return

	print("STAGE6_WEAPON_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE6_WEAPON_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
