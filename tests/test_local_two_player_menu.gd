extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	if not _expect(
		menu.menu_buttons.size() == 3
		and menu.PLAYER_COUNT_OPTIONS == [
			"2 PLAYERS",
			"KEYBOARD CONTROLS",
			"AUDIO SETTINGS",
		],
		"Main menu must offer local two-player play, controls, and audio only."
	):
		return

	menu._select_local_match()
	if not _expect(menu.showing_levels, "Local two-player choice did not open arena selection."):
		return
	menu._select_level("classic")
	await process_frame
	if not _expect(
		not menu.visible and not paused,
		"Selecting an arena did not start an unpaused local match."
	):
		return

	main_scene.queue_free()
	await process_frame
	print("Main menu starts only local two-player matches.")
	quit()
