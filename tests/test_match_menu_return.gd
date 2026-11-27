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
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	var scoreboard: Scoreboard = arena.get_node("Scoreboard")
	var pause_menu: PauseMenu = scoreboard.get_node("PauseMenu")
	var player_1: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	var ai_controller: AIController = arena.get_node("AIController")
	var audio_manager: Node = root.get_node("AudioManager")

	menu._select_local_match()
	menu._select_level("classic")
	await process_frame
	manager.player_1_score = 2
	manager.player_2_score = 1
	pause_menu.open_pause()
	pause_menu._on_pause_option_pressed(1)
	if not _expect(
		paused
		and pause_menu.current_screen == PauseMenu.MenuScreen.RESTART_CONFIRMATION
		and pause_menu.get_node("ConfirmationPanel").visible,
		"Restart did not open a distinct confirmation flow."
	):
		return
	pause_menu._on_confirmation_pressed(0)
	if not _expect(
		not paused
		and not pause_menu.visible
		and manager.match_state == MatchManager.MatchState.SETTING_UP
		and manager.match_mode == MatchManager.MatchMode.LOCAL_TWO_PLAYER
		and manager.player_1_score == 0
		and manager.player_2_score == 0,
		"Confirming restart did not restart in-place while preserving local mode."
	):
		return
	await physics_frame
	pause_menu.open_pause()
	pause_menu._on_pause_option_pressed(2)
	await process_frame
	if not _expect(
		menu.visible and menu.keyboard_navigator.enabled and paused
		and not pause_menu.visible
		and pause_menu.current_screen == PauseMenu.MenuScreen.HIDDEN
		and not pause_menu.get_node("ConfirmationPanel").visible
		and menu.selected_index == 0
		and menu.menu_buttons[0].has_focus()
		and audio_manager._menu_music.playing
		and not audio_manager._match_music.playing
		and player_1.input_reader.source is PlayerKeyboardInputSource
		and player_2.input_reader.source is PlayerKeyboardInputSource
		and manager.match_state == MatchManager.MatchState.SETTING_UP,
		"Returning from pause did not reset the selector, focus, audio, pause panel, and local inputs."
	):
		return
	menu._select_ai_match()
	menu._select_level("hazard-arena")
	await physics_frame
	if not _expect(
		not menu.visible and not paused
		and manager.match_mode == MatchManager.MatchMode.HUMAN_VS_AI
		and ai_controller.enabled
		and player_1.input_reader.source is PlayerKeyboardInputSource
		and player_2.input_reader.source is PlayerCommandInputSource
		and audio_manager._match_music.playing
		and not audio_manager._menu_music.playing,
		"A returned menu could not launch an unpaused AI match."
	):
		return

	manager.player_1_score = 3
	pause_menu.open_pause()
	pause_menu._on_pause_option_pressed(1)
	pause_menu._on_confirmation_pressed(0)
	if not _expect(
		not paused
		and manager.match_state == MatchManager.MatchState.SETTING_UP
		and manager.match_mode == MatchManager.MatchMode.HUMAN_VS_AI
		and ai_controller.enabled
		and player_2.input_reader.source is PlayerCommandInputSource
		and manager.player_1_score == 0,
		"Restarting in-place did not preserve the AI mode and command source."
	):
		return
	await physics_frame
	manager.match_state = MatchManager.MatchState.COMPLETE
	manager.match_ended.emit(arena.get_node("Player2"))
	scoreboard.call("_return_to_player_count_menu")
	if not _expect(
		menu.visible and menu.keyboard_navigator.enabled and paused
		and not scoreboard.winner_overlay.visible
		and menu.menu_buttons[0].has_focus()
		and audio_manager._menu_music.playing
		and not audio_manager._match_music.playing
		and not ai_controller.enabled,
		"Winner confirmation did not restore the selectable match menu."
	):
		return
	menu._select_local_match()
	menu._select_level("primary-flat")
	await physics_frame
	if not _expect(
		not menu.visible and not paused
		and manager.match_mode == MatchManager.MatchMode.LOCAL_TWO_PLAYER
		and not ai_controller.enabled
		and player_1.input_reader.source is PlayerKeyboardInputSource
		and player_2.input_reader.source is PlayerKeyboardInputSource
		and audio_manager._match_music.playing
		and not audio_manager._menu_music.playing,
		"A winner return could not launch a fresh local match."
	):
		return
	main_scene.queue_free()
	await process_frame
	print("Pause/winner returns and local/AI restart-in-place preserve distinct menu and match states.")
	quit()
