extends SceneTree

const LASER_EFFECT_SCRIPT := preload("res://scripts/laser_effect.gd")
const THUNDER_EFFECT_SCRIPT := preload("res://scripts/thunder_effect.gd")


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var mage_frames: SpriteFrames = load("res://data/animations/mage_frames.tres")
	var monster_frames: SpriteFrames = load("res://data/animations/blood_monster_frames.tres")
	var laser_frames: SpriteFrames = load("res://data/animations/laser_frames.tres")
	var thunder_frames: SpriteFrames = load("res://data/animations/thunder_frames.tres")
	if mage_frames == null or monster_frames == null or laser_frames == null or thunder_frames == null:
		_fail("一个或多个正式素材动画资源无法加载。")
		return
	if mage_frames.get_frame_count(&"walk") != 8 or mage_frames.get_frame_count(&"cast") != 8 or mage_frames.get_frame_count(&"death") != 8:
		_fail("魔法师行走、施法或死亡动画没有按8帧切分。")
		return
	if monster_frames.get_frame_count(&"idle") != 6 or monster_frames.get_frame_count(&"walk") != 8 or monster_frames.get_frame_count(&"hit") != 4 or monster_frames.get_frame_count(&"death") != 4:
		_fail("血怪动画帧数与素材文件不一致。")
		return
	if laser_frames.get_frame_count(&"fire") != 7 or thunder_frames.get_frame_count(&"strike") != 8:
		_fail("激光或闪电特效切分帧数不正确。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	var player_sprite := main.player.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	var player_collision := main.player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if player_sprite == null or player_collision == null or player_collision.shape == null:
		_fail("魔法师缺少AnimatedSprite2D或碰撞区域。")
		return
	main.player.movement_input = Vector2.LEFT
	main.player._physics_process(0.016)
	if not player_sprite.flip_h:
		_fail("魔法师向左移动时没有水平翻转。")
		return
	main.player.movement_input = Vector2.RIGHT
	main.player._physics_process(0.016)
	if player_sprite.flip_h:
		_fail("魔法师向右移动时仍然处于翻转状态。")
		return

	main._force_next_elite = true
	main._enter_combat_room(1)
	var enemy = main.enemies[0]
	var enemy_sprite := enemy.get_node_or_null("VisualRoot/AnimatedSprite2D") as AnimatedSprite2D
	var enemy_collision := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if enemy_sprite == null or enemy_collision == null or enemy_collision.shape == null:
		_fail("血怪缺少AnimatedSprite2D或碰撞区域。")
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
		_fail("释放技能时魔法师没有播放第4行动画。")
		return
	var thunder_count := 0
	for effect in get_nodes_in_group("combat_effects"):
		if effect.get_script() == THUNDER_EFFECT_SCRIPT:
			thunder_count += 1
	if thunder_count != 6:
		_fail("星环爆裂没有在房间中生成6道随机闪电。")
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
