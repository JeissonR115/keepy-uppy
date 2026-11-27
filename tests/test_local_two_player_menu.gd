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
		menu.menu_buttons.size() == 4
		and menu.PLAYER_COUNT_OPTIONS == [
			"2 PLAYERS",
			"PLAY VS AI",
			"KEYBOARD CONTROLS",
			"AUDIO SETTINGS",
		],
		"Main menu must offer local play, an AI opponent, controls, and audio."
	):
		return

	menu._select_local_match()
	if not _expect(
		menu.showing_levels
		and main_scene.get_node("Arena/MatchManager").match_mode
			== MatchManager.MatchMode.LOCAL_TWO_PLAYER
		and not main_scene.get_node("Arena/AIController").enabled,
		"Local two-player choice did not preserve the keyboard default."
	):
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

	var ai_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(ai_scene)
	await process_frame
	var ai_menu: PlayerCountMenu = ai_scene.get_node("PlayerCountMenu")
	var ai_manager: MatchManager = ai_scene.get_node("Arena/MatchManager")
	var ai_controller: AIController = ai_scene.get_node("Arena/AIController")
	ai_menu._select_ai_match()
	ai_menu._select_level("classic")
	for _frame in range(10):
		if ai_controller.decision_count > 0:
			break
		await physics_frame
	if not _expect(
		ai_manager.match_mode == MatchManager.MatchMode.HUMAN_VS_AI
		and ai_controller.enabled
		and ai_controller.decision_count > 0
		and ai_scene.get_node("Arena/Player1").input_reader.source is PlayerKeyboardInputSource
		and ai_scene.get_node("Arena/Player2").input_reader.source is PlayerCommandInputSource,
		"AI menu choice did not activate a policy-backed P2 source."
	):
		return
	ai_scene.queue_free()
	await process_frame
	print("Main menu preserves local play and starts the optional human-versus-AI mode.")
	quit()
