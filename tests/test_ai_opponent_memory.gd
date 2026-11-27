extends SceneTree

const UtilityEvaluator = preload("res://src/models/ai/ai_utility_evaluator.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _tie_prediction(observation: AIObservation) -> AITrajectoryPrediction:
	return AITrajectoryPrediction.new(
		PackedVector2Array([
			observation.balloon_position,
			Vector2(180.0, 140.0),
			Vector2(185.0, 140.0),
		]),
		PackedFloat32Array([0.0, 0.1, 0.2]),
		AITrajectoryPrediction.Status.COMPLETE,
		"",
		1.0 / float(Engine.physics_ticks_per_second)
	)


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("primary-flat")
	var ai_controller: AIController = arena.get_node("AIController")
	ai_controller.deactivate()
	for _frame in range(12):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if not _expect(
		manager.match_state == MatchManager.MatchState.ACTIVE,
		"Opponent-memory test match did not become active."
	):
		return

	var player_1: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	var balloon: BalloonController = arena.get_node("Balloon")
	var level_manager: LevelManager = arena.get_node("LevelManager")
	player_1.reset_for_round(Vector2(280.0, 152.0))
	player_2.reset_for_round(Vector2(40.0, 152.0))
	balloon.reset_round(Vector2(300.0, 100.0))
	balloon.arm_for_serve()
	manager.set_next_server(player_2)
	var movement_memory := AIOpponentMemory.new()
	for sample_index in range(12):
		await physics_frame
		player_1.global_position = Vector2(280.0, 152.0)
		player_1.velocity = Vector2(80.0, 0.0)
		player_1.is_dashing = sample_index % 2 == 0
		balloon.global_position = Vector2(300.0, 100.0)
		balloon.linear_velocity = Vector2.ZERO
		var observation := AIObservation.capture(
			player_1,
			player_2,
			balloon,
			manager,
			level_manager.get_selected_arena()
		)
		if not _expect(
			movement_memory.observe(observation),
			"Opponent memory rejected a fresh in-match movement sample."
		):
			return
		if sample_index == 0 and not _expect(
			not movement_memory.observe(observation),
			"Opponent memory counted the same physics tick twice."
		):
			return
	var movement_estimate := movement_memory.estimate()
	if not _expect(
		movement_estimate.sample_count == 12
		and movement_estimate.movement_right_rate > 0.9
		and movement_estimate.position_right_rate > 0.9
		and movement_estimate.dash_rate > 0.0
		and movement_estimate.balloon_response_rate > 0.0,
		"Movement, positioning, dash, or balloon-response patterns were not exposed."
	):
		return

	Input.action_release(PlayerActionCatalog.action_name(
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.ACTION_JUMP
	))
	player_2.reset_for_round(Vector2(240.0, 152.0))
	player_1.reset_for_round(Vector2(72.0, 152.0))
	for _frame in range(4):
		await physics_frame
	var jump_memory := AIOpponentMemory.new()
	var grounded_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	if not _expect(
		grounded_observation.player_1_is_on_floor
		and jump_memory.observe(grounded_observation),
		"P1 was not grounded for the jump-pattern sample."
	):
		return
	Input.action_press(PlayerActionCatalog.action_name(
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.ACTION_JUMP
	))
	await physics_frame
	await physics_frame
	var jump_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	Input.action_release(PlayerActionCatalog.action_name(
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.ACTION_JUMP
	))
	if not _expect(
		jump_memory.observe(jump_observation)
		and jump_memory.estimate().jump_rate > 0.0,
		"Opponent memory did not estimate a grounded-to-jump transition."
	):
		return

	player_1.reset_for_round(Vector2(24.0, 152.0))
	for _frame in range(4):
		await physics_frame
	var passive_memory := AIOpponentMemory.new()
	for _sample_index in range(AIOpponentMemory.MAX_SAMPLES + 6):
		await physics_frame
		player_1.global_position = Vector2(24.0, 152.0)
		player_1.velocity = Vector2.ZERO
		player_1.is_dashing = false
		balloon.global_position = Vector2(80.0, 100.0)
		balloon.linear_velocity = Vector2.ZERO
		var observation := AIObservation.capture(
			player_1,
			player_2,
			balloon,
			manager,
			level_manager.get_selected_arena()
		)
		if not _expect(
			passive_memory.observe(observation),
			"Opponent memory stopped recording fresh passive-rival samples."
		):
			return
	var passive_estimate := passive_memory.estimate()
	var adaptive_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var prediction := _tie_prediction(adaptive_observation)
	var balanced_configuration := AIConfiguration.new()
	var adaptive_configuration := AIConfiguration.new()
	adaptive_configuration.play_style = AIConfiguration.PlayStyle.ADAPTIVE
	var adaptive_default_decision: AIDecision = UtilityEvaluator.evaluate(
		adaptive_observation,
		prediction,
		adaptive_configuration
	)
	var balanced_decision: AIDecision = UtilityEvaluator.evaluate(
		adaptive_observation,
		prediction,
		balanced_configuration
	)
	var adaptive_decision: AIDecision = UtilityEvaluator.evaluate(
		adaptive_observation,
		prediction,
		adaptive_configuration,
		passive_estimate
	)
	if not _expect(
		passive_estimate.sample_count == AIOpponentMemory.MAX_SAMPLES
		and passive_estimate.movement_idle_rate > 0.9
		and passive_estimate.position_left_rate > 0.9
		and adaptive_default_decision.selected_action.intent
			== balanced_decision.selected_action.intent
		and balanced_decision.selected_action.intent == AIAction.Intent.INTERCEPT
		and adaptive_decision.selected_action.intent == AIAction.Intent.RETURN,
		"Bounded passive-rival estimates did not alter the adaptive policy from its balanced baseline."
	):
		return

	movement_memory.reset()
	if not _expect(
		movement_memory.estimate().sample_count == 0,
		"Opponent memory reset retained prior match observations."
	):
		return

	print("Opponent memory bounded movement/position/jump/dash/response estimates and adapted policy priorities.")
	main_scene.queue_free()
	await process_frame
	quit()
