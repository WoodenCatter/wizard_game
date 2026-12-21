extends SceneTree

const LASER_EFFECT_SCRIPT := preload("res://scripts/effects/laser_effect.gd")
const PRISM_BEAM_EFFECT_SCRIPT := preload("res://scripts/effects/prism_beam_effect.gd")
const THUNDER_EFFECT_SCRIPT := preload("res://scripts/effects/thunder_effect.gd")


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var catalog := root.get_node_or_null("WeaponCatalog")
	if catalog == null:
		_fail("WeaponCatalog自动加载失败。")
		return
	var laser_frames: SpriteFrames = load("res://data/animations/laser_frames.tres")
	var thunder_frames: SpriteFrames = load("res://data/animations/thunder_frames.tres")
	if laser_frames == null or thunder_frames == null:
		_fail("一个或多个正式素材动画资源无法加载。")
		return
	if laser_frames.get_frame_count(&"fire") != 7 or thunder_frames.get_frame_count(&"strike") != 8:
		_fail("激光或闪电特效切分帧数不正确。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	var player_sprite := main.player.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	var idle_collision_1 := main.player.get_node_or_null("CollisionShape2D_idle_1") as CollisionShape2D
	var idle_collision_2 := main.player.get_node_or_null("CollisionShape2D_idle_2") as CollisionShape2D
	var walk_collision_1 := main.player.get_node_or_null("CollisionShape2D_walk_1") as CollisionShape2D
	var walk_collision_2 := main.player.get_node_or_null("CollisionShape2D_walk_2") as CollisionShape2D
	if player_sprite == null or idle_collision_1 == null or idle_collision_2 == null or walk_collision_1 == null or walk_collision_2 == null:
		_fail("玩家史莱姆缺少AnimatedSprite2D或组合碰撞区域。")
		return
	for animation_name in [&"idle", &"walk", &"cast", &"death"]:
		if player_sprite.sprite_frames.get_frame_count(animation_name) != 4:
			_fail("玩家史莱姆的%s动画没有正确切分为4帧。" % String(animation_name))
			return
	var body_frame := player_sprite.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture
	var cast_frame := player_sprite.sprite_frames.get_frame_texture(&"cast", 2) as AtlasTexture
	var weapon_sprite := main.player.get_node_or_null("WeaponVisual") as Sprite2D
	if body_frame == null or body_frame.atlas.resource_path != "res://assets/characters/player_slime/player_slime_sheet_v1.png":
		_fail("玩家没有使用新的无武器史莱姆图集。")
		return
	if cast_frame == null or cast_frame.atlas.resource_path != "res://assets/characters/player_slime/player_slime_sheet_v1.png":
		_fail("史莱姆施法动作没有使用同一张4×4图集。")
		return
	if player_sprite.scale.x > 0.31:
		_fail("玩家史莱姆的显示尺寸仍然过大。")
		return
	if weapon_sprite == null or weapon_sprite.texture == null or weapon_sprite.texture.resource_path != "res://assets/weapons/glintstone_staff.png":
		_fail("初始辉石法杖没有作为独立武器贴到角色手部。")
		return
	if weapon_sprite.z_index >= player_sprite.z_index:
		_fail("独立法杖没有放在史莱姆身体下层，触手无法自然遮住握持位置。")
		return
	var currency_hud := main.find_child("CurrencyHUD", true, false) as HBoxContainer
	if currency_hud == null or main._currency_value_labels.size() != 3:
		_fail("右上角没有创建三种货币的贴图HUD。")
		return
	for currency_id in [&"silver", &"gold", &"diamond"]:
		var currency_icon := currency_hud.find_child("%sIcon" % String(currency_id).capitalize(), true, false) as TextureRect
		var currency_frame := currency_icon.texture as AtlasTexture if currency_icon != null else null
		var currency_value := main._currency_value_labels.get(currency_id) as Label
		if currency_frame == null or currency_frame.atlas.resource_path != "res://assets/props/currency_pickups_sheet.png":
			_fail("右上角的%s没有使用实际货币贴图。" % String(currency_id))
			return
		if currency_value == null or not currency_value.text.is_valid_int():
			_fail("右上角货币图标旁没有保留可读的数量。")
			return
	var health_bar := main.find_child("PlayerHealthBar", true, false) as ProgressBar
	if health_bar == null or main._health_label.text.contains(".") or " / " not in main._health_label.text:
		_fail("玩家生命没有使用长血条或中间的整数当前值/上限显示。")
		return
	if not main._left_button is CooldownActionButton or not main._right_button is CooldownActionButton:
		_fail("左右技能没有使用带贴图与冷却填充的动作按钮。")
		return
	main._update_hud()
	if main._left_button.size.y < 118.0 or "\n" not in main._left_button._label.text:
		_fail("技能按钮没有纵向加高，或技能状态没有独占第二行。")
		return
	main._left_button.set_visual_state(6.0, 12.0, false)
	if not is_equal_approx(main._left_button._ready_ratio, 0.5):
		_fail("技能按钮的自下向上冷却填充比例不正确。")
		return
	main.player.movement_input = Vector2.LEFT
	main.player._physics_process(0.016)
	if not player_sprite.flip_h or weapon_sprite.position.x <= 0.0:
		_fail("史莱姆向左移动时身体、法杖或碰撞箱没有一起水平翻转。")
		return
	if not idle_collision_1.disabled or not idle_collision_2.disabled or walk_collision_1.disabled or walk_collision_2.disabled or walk_collision_1.position.x >= 0.0:
		_fail("向左行走时没有启用并镜像两个组合行走碰撞箱。")
		return
	main.player.movement_input = Vector2.RIGHT
	main.player._physics_process(0.016)
	if player_sprite.flip_h or weapon_sprite.position.x >= 0.0:
		_fail("史莱姆向右移动时身体或独立法杖仍然处于翻转状态。")
		return
	main.player.movement_input = Vector2.ZERO
	main.player._physics_process(0.016)
	var idle_weapon_position := weapon_sprite.position
	if idle_collision_1.disabled or idle_collision_2.disabled or not walk_collision_1.disabled or not walk_collision_2.disabled:
		_fail("待机时没有同时启用两个待机碰撞箱。")
		return
	if not is_equal_approx(GrayboxPlayer.STAFF_DISPLAY_HEIGHT, 68.0):
		_fail("史莱姆携带的法杖尺寸不正确。")
		return
	main.player.take_damage(0.1)
	main.player._physics_process(0.01)
	if player_sprite.animation == &"hit" or not player_sprite.modulate.is_equal_approx(Color("#ff7777")):
		_fail("玩家受击后仍切换动作，或没有只使用红色闪烁反馈。")
		return
	main.player.restore_full_health()
	main.player.set_buff_visuals(true, true)
	var frenzy_ring := main.player.get_node_or_null("BuffVisuals/FrenzyRing") as Sprite2D
	var bloodlust_ring := main.player.get_node_or_null("BuffVisuals/BloodlustRing") as Sprite2D
	if frenzy_ring == null or bloodlust_ring == null or not frenzy_ring.visible or not bloodlust_ring.visible:
		_fail("狂暴与嗜血法环没有同时显示。")
		return
	if bloodlust_ring.scale.x <= frenzy_ring.scale.x * 1.35:
		_fail("两种Buff法环半径过近，叠加时会互相遮挡。")
		return
	var buff_visuals := main.player.get_node_or_null("BuffVisuals") as Node2D
	if buff_visuals == null or buff_visuals.position.y >= 0.0:
		_fail("狂暴与嗜血法环没有向上靠近角色脚部。")
		return
	main.player.set_buff_visuals(false, false)

	var themed_menus: Array[Control] = [
		main._pause_overlay,
		main._workbench_menu,
		main._skill_terminal_menu,
		main._accessibility_menu,
	]
	for themed_menu in themed_menus:
		var parchment := themed_menu.find_child("ParchmentBackground", true, false) as TextureRect
		if parchment == null or parchment.texture == null or parchment.texture.resource_path != "res://assets/ui/parchment_menu_panel_dark.png":
			_fail("暂停、成长、技能或设置页面没有共用暗色像素羊皮纸界面。")
			return
		var uses_menu_font := false
		for menu_button_node in themed_menu.find_children("*", "Button", true, false):
			var menu_button := menu_button_node as Button
			if menu_button != null and menu_button.has_theme_font_override("font"):
				var menu_font := menu_button.get_theme_font("font")
				if menu_font != null and menu_font.resource_path == "res://assets/fonts/LXGWZhenKai/LXGWZhenKaiGB-Regular.ttf":
					uses_menu_font = true
					break
		if not uses_menu_font:
			_fail("一个羊皮纸菜单没有使用新的游戏风格中文字体。")
			return

	main._force_next_elite = true
	main._enter_combat_room(1)
	var enemy = main.enemies[0]
	var enemy_sprite := enemy.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	var enemy_collision := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if enemy_sprite == null or enemy_collision == null or enemy_collision.shape == null:
		_fail("血怪缺少AnimatedSprite2D或碰撞区域。")
		return
	for animation_name in [&"idle", &"walk", &"attack", &"death"]:
		if enemy_sprite.sprite_frames.get_frame_count(animation_name) != 4:
			_fail("新版血怪的%s动画没有正确切分为4帧。" % String(animation_name))
			return
	enemy.global_position = main.player.global_position + Vector2(180.0, 0.0)
	main._attack_timer = 0.0
	main._update_auto_attack(0.016)
	var has_laser := false
	for effect in get_nodes_in_group("combat_effects"):
		if effect.get_script() == LASER_EFFECT_SCRIPT:
			has_laser = true
	if not has_laser:
		_fail("普通攻击没有生成projetilNew激光场景。")
		return

	main._skill_one_cooldown = 0.0
	main._cast_skill_one()
	if player_sprite.animation != &"cast":
		_fail("释放技能时史莱姆没有播放施法动作组。")
		return
	player_sprite.frame = 1
	main.player._update_weapon_attachment()
	if weapon_sprite.position.x >= 0.0 or weapon_sprite.position.y >= idle_weapon_position.y - 30.0:
		_fail("史莱姆施法上举帧中法杖没有跟随触手明显抬高。")
		return
	if idle_collision_1.disabled or idle_collision_2.disabled or not walk_collision_1.disabled or not walk_collision_2.disabled:
		_fail("史莱姆施法时没有切回两个稳定的待机碰撞箱。")
		return
	var thunder_count := 0
	for effect in get_nodes_in_group("combat_effects"):
		if effect.get_script() == THUNDER_EFFECT_SCRIPT:
			thunder_count += 1
	if thunder_count != 6:
		_fail("闪电没有在房间中生成6道随机闪电。")
		return
	for effect in get_nodes_in_group("combat_effects"):
		if is_instance_valid(effect):
			effect.queue_free()
	await process_frame
	main._enter_combat_room(1)
	main.room_obstacles.clear()
	var no_obstacles: Array[Rect2] = []
	main.room_visual.configure(main.room_rect, false, true, no_obstacles)
	main.player.global_position = main.room_rect.get_center()
	main.enemies[0].global_position = main.player.global_position + Vector2(120.0, 0.0)
	main._equip_weapon(catalog.make_weapon(&"prism", &"B"), false)
	main._fire_piercing(main.enemies[0])
	var prism_effect_found := false
	for effect in get_nodes_in_group("combat_effects"):
		if effect.get_script() == PRISM_BEAM_EFFECT_SCRIPT:
			var total_beam_length := 0.0
			for segment in effect._segments:
				total_beam_length += segment[0].distance_to(segment[1])
			prism_effect_found = (
				effect._segments.size() == 2
				and is_equal_approx(effect.beam_half_width, 8.4)
				and total_beam_length > main._get_attack_range() * 1.5
			)
	if not prism_effect_found:
		_fail("B级棱镜光束没有完整延伸到两面墙，或宽度没有缩小到原先约30%。")
		return

	main._enter_combat_room(1)
	main.player.take_damage(99999.0)
	if player_sprite.animation != &"death" or main.room_mode != main.RoomMode.COMBAT:
		_fail("玩家被击败时没有开始死亡动画，或过早返回了初始房间。")
		return
	await create_timer(main.player.get_death_animation_duration() * 0.55).timeout
	if main.room_mode != main.RoomMode.COMBAT:
		_fail("死亡动画尚未完成时已经返回初始房间。")
		return
	await create_timer(main.player.get_death_animation_duration() * 0.55 + 0.08).timeout
	if main.room_mode != main.RoomMode.HUB:
		_fail("死亡动画完成后没有返回初始房间。")
		return

	print("ASSET_INTEGRATION_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("ASSET_INTEGRATION_SMOKE_TEST_FAILED: %s" % message)
	paused = false
	quit(1)
