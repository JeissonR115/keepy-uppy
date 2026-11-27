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
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.coin_toss_override = 1
	root.add_child(main_scene)
	await process_frame

	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("classic")
	for _frame in range(120):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame

	var player_1: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	var balloon: BalloonController = arena.get_node("Balloon")
	var ai_controller: AIController = arena.get_node("AIController")
	if not _expect(
		manager.match_state == MatchManager.MatchState.ACTIVE
		and manager.expected_balloon_player == player_2
		and ai_controller.enabled,
		"AI match did not activate with P2 as the expected contact player."
	):
		return

	var stale_command := PlayerInputCommand.new()
	stale_command.horizontal = 1.0
	stale_command.held_actions.append(PlayerActionCatalog.ACTION_JUMP)
	stale_command.just_pressed_actions.append(PlayerActionCatalog.ACTION_DASH)
	ai_controller._command_source.submit(stale_command)
	ai_controller._previous_intent = AIAction.Intent.DASH_INTERCEPT
	ai_controller._previous_transition_id = "stale-transition"
	ai_controller._path_progress.observe(
		"stale-transition",
		player_2.global_position,
		player_2.global_position + Vector2.RIGHT * 32.0,
		ai_controller.decision_count
	)

	var player_position := player_2.global_position
	var player_velocity := player_2.velocity
	var contact_prediction := balloon.predict_normal_contact_result(player_2)
	balloon._queue_player_contact(
		player_2,
		BalloonController.ContactType.NORMAL,
		contact_prediction["impulse"],
		contact_prediction["direction"],
		contact_prediction["approach_speed"]
	)
	manager.resolve_pending_contacts()

	var source := ai_controller._command_source
	if not _expect(
		manager.round_has_valid_contact
		and manager.expected_balloon_player == player_1
		and source.get_axis(PlayerActionCatalog.ACTION_LEFT, PlayerActionCatalog.ACTION_RIGHT) == 0.0
		and not source.is_pressed(PlayerActionCatalog.ACTION_JUMP)
		and not source.is_just_pressed(PlayerActionCatalog.ACTION_DASH)
		and ai_controller._previous_intent == AIAction.Intent.WAIT
		and ai_controller._previous_transition_id.is_empty()
		and ai_controller._path_progress.active_edge_id.is_empty()
		and player_2.global_position == player_position
		and player_2.velocity == player_velocity,
		"Accepted P2 contact did not clear stale AI input/policy state without changing player physics."
	):
		return

	for _frame in range(8):
		await physics_frame
		if ai_controller.last_decision != null:
			break
	if not _expect(
		ai_controller.last_observation != null
		and ai_controller.last_observation.expected_balloon_player_id
			== PlayerActionCatalog.PLAYER_ONE_PREFIX
		and ai_controller.last_decision != null,
		"AI did not reevaluate from the authoritative P1 turn after clearing stale commands."
	):
		return
	for action in ai_controller.last_decision.candidates:
		if action.intent in [
			AIAction.Intent.INTERCEPT,
			AIAction.Intent.JUMP_INTERCEPT,
			AIAction.Intent.DASH_INTERCEPT,
		] and not _expect(not action.eligible, "AI selected a contact action outside its turn."):
			return

	print("Accepted contact cleared stale AI commands and re-evaluated from the new authoritative turn.")
	main_scene.queue_free()
	await process_frame
	quit(0)
