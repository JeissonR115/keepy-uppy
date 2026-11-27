extends SceneTree

const MovementConstants = preload("res://src/models/player/player_movement_constants.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _command(
	horizontal: float = 0.0,
	vertical: float = 0.0,
	held_actions: PackedStringArray = PackedStringArray(),
	pressed_actions: PackedStringArray = PackedStringArray()
) -> PlayerInputCommand:
	var command := PlayerInputCommand.new()
	command.horizontal = horizontal
	command.vertical = vertical
	command.held_actions = held_actions
	command.just_pressed_actions = pressed_actions
	return command


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	var player_1: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	if not _expect(
		manager.set_match_mode(MatchManager.MatchMode.HUMAN_VS_AI),
		"Could not select the explicit human-versus-AI input mode during setup."
	):
		return
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("classic")
	arena.get_node("AIController").deactivate()
	for _frame in range(12):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if not _expect(
		manager.match_state == MatchManager.MatchState.ACTIVE,
		"Match setup did not finish before command-control testing."
	):
		return

	var command_source := PlayerCommandInputSource.new()
	if not _expect(
		player_2.set_ai_input_source(command_source),
		"Could not attach the P2 command source in human-versus-AI mode."
	):
		return

	var previous_right_events := InputMap.action_get_events("player_1_right")
	InputMap.action_erase_events("player_1_right")
	var remapped_right := InputEventKey.new()
	remapped_right.physical_keycode = KEY_P
	InputMap.action_add_event("player_1_right", remapped_right)
	Input.action_release("player_1_right")
	var simulated_key := remapped_right.duplicate() as InputEventKey
	simulated_key.pressed = true
	Input.parse_input_event(simulated_key)
	var player_1_start := player_1.global_position
	for _frame in range(12):
		await physics_frame
	var player_1_responded_to_remap := player_1.global_position.x > player_1_start.x
	simulated_key.pressed = false
	Input.parse_input_event(simulated_key)
	InputMap.action_erase_events("player_1_right")
	for event: InputEvent in previous_right_events:
		InputMap.action_add_event("player_1_right", event)
	if not _expect(
		player_1_responded_to_remap
		and player_1.input_reader.source is PlayerKeyboardInputSource
		and player_2.input_reader.source == command_source,
		"Human-versus-AI mode changed P1's remappable keyboard ownership."
	):
		return

	player_2.reset_for_round(Vector2(200, 152))
	for _frame in range(3):
		await physics_frame

	var start_position := player_2.global_position
	command_source.submit(_command(1.0))
	for _frame in range(12):
		await physics_frame
	if not _expect(
		player_2.global_position.x > start_position.x,
		"Command-source horizontal intent did not move P2 through PlayerController."
	):
		return

	var moving_speed := absf(player_2.velocity.x)
	command_source.submit(_command())
	for _frame in range(8):
		await physics_frame
	if not _expect(
		absf(player_2.velocity.x) < moving_speed,
		"Neutral command did not use normal controller deceleration."
	):
		return

	player_2.reset_for_round(Vector2(200, 152))
	for _frame in range(3):
		await physics_frame
	if not _expect(
		not player_2.jump_input_blocked_until_release,
		"Neutral input after reset did not satisfy the controller's jump-release gate."
	):
		return
	command_source.submit(_command(
		1.0,
		0.0,
		PackedStringArray([PlayerActionCatalog.ACTION_JUMP]),
		PackedStringArray([PlayerActionCatalog.ACTION_JUMP])
	))
	await physics_frame
	if not _expect(
		player_2.velocity.x > 0.0 and player_2.velocity.y < 0.0,
		"Combined movement and jump command did not use the shared controller path."
	):
		return

	command_source.submit(_command(
		1.0,
		0.0,
		PackedStringArray([PlayerActionCatalog.ACTION_JUMP]),
		PackedStringArray([PlayerActionCatalog.ACTION_DASH])
	))
	for _frame in range(8):
		await physics_frame
		if player_2.movement_state == PlayerController.MovementState.DASH:
			break
	if not _expect(
		player_2.movement_state == PlayerController.MovementState.DASH
		and not player_2.dash_available,
		"Dash edge did not activate and consume the normal P2 dash."
	):
		return

	var climb_wall := StaticBody2D.new()
	climb_wall.position = Vector2(8, 80)
	climb_wall.collision_layer = 1
	climb_wall.add_to_group("climbable_wall")
	var climb_wall_shape := CollisionShape2D.new()
	var climb_wall_rectangle := RectangleShape2D.new()
	climb_wall_rectangle.size = Vector2(2, 500)
	climb_wall_shape.shape = climb_wall_rectangle
	climb_wall.add_child(climb_wall_shape)
	arena.add_child(climb_wall)
	player_2.reset_for_round(Vector2(14, 80))
	if not _expect(
		player_2.jump_input_blocked_until_release
		and is_zero_approx(player_2.input_reader.horizontal_intent())
		and not player_2.input_reader.is_pressed(PlayerActionCatalog.ACTION_GRAB),
		"Round reset did not clear held intent or re-arm jump-release gating."
	):
		return
	for _frame in range(3):
		await physics_frame
	if not _expect(
		not player_2.jump_input_blocked_until_release,
		"Jump remained blocked after the command source had emitted a neutral/released state."
	):
		return
	command_source.submit(_command(
		0.0,
		-1.0,
		PackedStringArray([PlayerActionCatalog.ACTION_GRAB])
	))
	for _frame in range(6):
		await physics_frame
		if player_2.movement_state == PlayerController.MovementState.CLIMB:
			break
	if not _expect(
		player_2.movement_state == PlayerController.MovementState.CLIMB
		and is_equal_approx(player_2.velocity.y, MovementConstants.CLIMB_UP_SPEED),
		"Grab-held and vertical command did not climb through the shared controller."
	):
		return

	command_source.submit(_command(
		1.0,
		0.0,
		PackedStringArray([PlayerActionCatalog.ACTION_JUMP]),
		PackedStringArray([PlayerActionCatalog.ACTION_DASH])
	))
	manager.restart_match()
	if not _expect(
		manager.match_mode == MatchManager.MatchMode.HUMAN_VS_AI
		and is_zero_approx(player_2.input_reader.horizontal_intent())
		and not player_2.input_reader.jump_held()
		and not player_2.input_reader.is_just_pressed(PlayerActionCatalog.ACTION_DASH)
		and player_2.jump_input_blocked_until_release,
		"New-match reset retained old AI commands or lost jump-release gating."
	):
		return

	print("P2 commands drive movement, neutral deceleration, combined jump, dash, and climb.")
	quit()
