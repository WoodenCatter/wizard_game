extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	var main := scene.instantiate()
	root.add_child(main)
	for _index in range(6):
		await process_frame
	main._left_button.visible = true
	main._right_button.visible = true
	main._clench_button.visible = true
	main.player.health = main.player.max_health * 0.61
	main._bloodlust_cooldown = 10.0
	main._skill_three_active = 3.0
	main._update_hud()
	await process_frame
	_save_viewport("res://artifacts/ui_hud_preview.png")

	main._skill_terminal_menu.open_menu()
	await process_frame
	_save_viewport("res://artifacts/ui_skill_menu_preview.png")
	quit(0)


func _save_viewport(path: String) -> void:
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(path)
