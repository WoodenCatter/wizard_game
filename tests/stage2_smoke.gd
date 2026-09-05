extends SceneTree


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var state := root.get_node_or_null("GameState")
	if state == null:
		_fail("GameState自动加载失败。")
		return

	if state.get_upgrade_cost(&"max_health") != 5:
		_fail("生命首次升级费用不是5银币。")
		return
	state.add_currency(&"silver", 15)
	if not bool(state.purchase_upgrade(&"max_health").success):
		_fail("第一次生命升级失败。")
		return
	if state.get_upgrade_cost(&"max_health") != 10 or state.get_max_health() != 12.0:
		_fail("生命升级后的费用或属性不正确。")
		return
	if not bool(state.purchase_upgrade(&"max_health").success) or state.get_max_health() != 14.0:
		_fail("第二次生命升级失败。")
		return

	state.add_currency(&"gold", 20)
	if not bool(state.purchase_upgrade(&"skill_1").success) or state.get_skill_one_damage() != 18.0:
		_fail("闪电独立升级失败。")
		return
	state.add_currency(&"diamond", 100)
	if not bool(state.unlock_skill(&"skill_bloodlust").success) or not state.is_skill_unlocked(&"skill_bloodlust"):
		_fail("嗜血解锁失败。")
		return
	if state.cycle_equipped_skill(&"left") != &"skill_bloodlust":
		_fail("嗜血无法装备到左看技能槽。")
		return
	if state.get_equipped_skill(&"left") == state.get_equipped_skill(&"right"):
		_fail("左右技能槽出现重复技能。")
		return

	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	if main.player.max_health != 14.0:
		_fail("永久生命属性没有应用到玩家。")
		return
	main._workbench_menu.open_menu()
	if not main._workbench_menu.visible:
		_fail("工作台菜单无法打开。")
		return
	main._workbench_menu.confirm_selection()
	if main._workbench_menu._feedback_label.text.is_empty():
		_fail("余额不足时没有显示购买失败原因。")
		return
	main._workbench_menu.navigate(1)
	if not main._workbench_menu._feedback_label.text.is_empty():
		_fail("切换工作台项目后仍保留上一个项目的失败提示。")
		return
	main._workbench_menu.close_menu()
	if main._workbench_menu.OPTIONS.has(&"skill_1") or not main._skill_terminal_menu.OPTIONS.has(&"skill_bloodlust"):
		_fail("技能升级仍留在工作台，或独立技能装置缺少新技能。")
		return
	main._enter_combat_room(1)
	main._cast_equipped_skill(&"left")
	if main._bloodlust_active <= 0.0:
		_fail("装备后的嗜血没有进入5秒生效状态。")
		return

	print("STAGE2_SMOKE_TEST_OK")
	quit(0)


func _fail(message: String) -> void:
	push_error("STAGE2_SMOKE_TEST_FAILED: %s" % message)
	quit(1)
