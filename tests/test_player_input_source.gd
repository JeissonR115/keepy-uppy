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

	var manager: MatchManager = main_scene.get_node("Arena/MatchManager")
	var player_1: PlayerController = main_scene.get_node("Arena/Player1")
	var player_2: PlayerController = main_scene.get_node("Arena/Player2")
	if not _expect(
		manager.match_mode == MatchManager.MatchMode.LOCAL_TWO_PLAYER
		and player_1.input_reader.source is PlayerKeyboardInputSource
		and player_2.input_reader.source is PlayerKeyboardInputSource,
		"Local two-player mode must default both players to their remappable keyboard sources."
	):
		return
	if not _expect(
		not player_2.can_use_ai_input_source(),
		"Player 2 must not select AI input in the default local mode."
	):
		return

	if not _expect(
		manager.set_match_mode(MatchManager.MatchMode.HUMAN_VS_AI)
		and player_2.can_use_ai_input_source()
		and not player_1.can_use_ai_input_source(),
		"AI input eligibility must be limited to Player 2 in explicit human-versus-AI mode."
	):
		return
	var player_1_episode_source := PlayerCommandInputSource.new()
	if not _expect(
		player_1.input_reader.set_source(player_1_episode_source)
		and not player_1.can_use_ai_input_source(),
		"Episode command input could not target P1 without changing normal AI ownership."
	):
		return
	player_1.use_keyboard_input_source()

	var command_source := PlayerCommandInputSource.new()
	if not _expect(
		player_2.set_ai_input_source(command_source),
		"Player 2 could not select the typed command source in human-versus-AI mode."
	):
		return
	var command := PlayerInputCommand.new()
	command.horizontal = 0.75
	command.vertical = -0.5
	command.held_actions = PackedStringArray([
		PlayerActionCatalog.ACTION_JUMP,
		PlayerActionCatalog.ACTION_GRAB,
	])
	command.just_pressed_actions = PackedStringArray([
		PlayerActionCatalog.ACTION_JUMP,
		PlayerActionCatalog.ACTION_DASH,
	])
	command.just_released_actions = PackedStringArray([PlayerActionCatalog.ACTION_GRAB])
	command_source.submit(command)
	if not _expect(
		is_equal_approx(player_2.input_reader.horizontal_intent(), 0.75)
		and is_equal_approx(player_2.input_reader.vertical_intent(), -0.5)
		and player_2.input_reader.jump_held()
		and player_2.input_reader.is_pressed(PlayerActionCatalog.ACTION_GRAB)
		and player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_JUMP)
		and not player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_JUMP)
		and player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_DASH)
		and not player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_DASH)
		and player_2.input_reader.is_just_released(PlayerActionCatalog.ACTION_GRAB)
		and not player_2.input_reader.is_just_released(PlayerActionCatalog.ACTION_GRAB)
		and player_1.input_reader.source is PlayerKeyboardInputSource,
		"Typed commands or one-shot edges leaked across input ownership."
	):
		return

	var replacement_source := PlayerCommandInputSource.new()
	command_source.submit(PlayerInputCommand.new())
	var stale_edge := PlayerInputCommand.new()
	stale_edge.just_pressed_actions = PackedStringArray([PlayerActionCatalog.ACTION_JUMP])
	command_source.submit(stale_edge)
	if not _expect(
		player_2.set_ai_input_source(replacement_source)
		and not player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_JUMP),
		"Changing source replayed an edge from the previously selected provider."
	):
		return
	command_source.submit(stale_edge)
	if not _expect(
		player_2.set_ai_input_source(command_source)
		and not player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_JUMP),
		"Re-selecting a provider replayed its stale one-shot edge."
	):
		return

	player_2.reset_for_round(Vector2(248, 144))
	if not _expect(
		is_zero_approx(player_2.input_reader.horizontal_intent())
		and not player_2.input_reader.jump_held()
		and not player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_DASH),
		"Round reset did not clear held intent and one-shot input edges."
	):
		return

	if not _expect(
		manager.set_match_mode(MatchManager.MatchMode.LOCAL_TWO_PLAYER)
		and player_2.input_reader.source is PlayerKeyboardInputSource,
		"Returning to local mode did not restore Player 2's keyboard source."
	):
		return

	main_scene.queue_free()
	await process_frame
	print("P2 input source ownership, explicit AI-mode gating, one-shot commands, and reset verified.")
	quit()
