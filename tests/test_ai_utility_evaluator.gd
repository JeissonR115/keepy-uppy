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


func _find_action(decision: AIDecision, intent: AIAction.Intent) -> AIAction:
	for candidate: AIAction in decision.candidates:
		if candidate.intent == intent:
			return candidate
	return null


func _prediction_for(observation: AIObservation) -> AITrajectoryPrediction:
	return AITrajectoryPrediction.new(
		PackedVector2Array([
			observation.balloon_position,
			Vector2(230.0, 80.0),
			Vector2(220.0, 95.0),
		]),
		PackedFloat32Array([0.0, 0.1, 0.2]),
		AITrajectoryPrediction.Status.COMPLETE,
		"",
		1.0 / float(Engine.physics_ticks_per_second)
	)


func _tie_prediction_for(observation: AIObservation) -> AITrajectoryPrediction:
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
	if not _expect(
		manager.set_match_mode(MatchManager.MatchMode.HUMAN_VS_AI),
		"Could not configure human-versus-AI mode before the match."
	):
		return
	var level_manager: LevelManager = arena.get_node("LevelManager")
	var player_1: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	var balloon: BalloonController = arena.get_node("Balloon")
	var setup_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var setup_decision: AIDecision = UtilityEvaluator.evaluate(setup_observation, null)
	if not _expect(
		setup_decision.selected_action.intent == AIAction.Intent.WAIT
		and setup_decision.selected_action.reason == "gameplay_input_unavailable"
		and not _find_action(setup_decision, AIAction.Intent.INTERCEPT).eligible,
		"Utility evaluator proposed gameplay actions before the match became active."
	):
		return
	if not _expect(
		manager.set_match_mode(MatchManager.MatchMode.LOCAL_TWO_PLAYER),
		"Could not switch to local mode to verify the AI-mode hard constraint."
	):
		return
	var local_mode_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var local_mode_decision: AIDecision = UtilityEvaluator.evaluate(
		local_mode_observation,
		null
	)
	if not _expect(
		local_mode_decision.selected_action.intent == AIAction.Intent.WAIT
		and local_mode_decision.selected_action.reason == "human_vs_ai_mode_required",
		"Utility evaluator proposed an AI action in local two-player mode."
	):
		return
	if not _expect(
		manager.set_match_mode(MatchManager.MatchMode.HUMAN_VS_AI),
		"Could not restore human-versus-AI mode before starting the match."
	):
		return
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("primary-flat")
	arena.get_node("AIController").deactivate()
	for _frame in range(12):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if not _expect(
		manager.match_state == MatchManager.MatchState.ACTIVE,
		"Utility test match did not enter the active state."
	):
		return

	var command_source := PlayerCommandInputSource.new()
	if not _expect(
		player_2.set_ai_input_source(command_source),
		"Could not attach the P2 command source for the utility test."
	):
		return
	player_1.reset_for_round(Vector2(24.0, 152.0))
	player_2.reset_for_round(Vector2(240.0, 152.0))
	for _frame in range(3):
		await physics_frame
	balloon.reset_round(Vector2(80.0, 48.0))
	balloon.linear_velocity = Vector2.ZERO
	balloon.arm_for_serve()
	manager.set_next_server(player_2)

	var observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var prediction := _tie_prediction_for(observation)
	var decision: AIDecision = UtilityEvaluator.evaluate(observation, prediction)
	var repeated_decision: AIDecision = UtilityEvaluator.evaluate(observation, prediction)
	var resource_decision: AIDecision = UtilityEvaluator.evaluate(
		observation,
		_prediction_for(observation)
	)
	if not _expect(
		decision != null and repeated_decision != null,
		"Utility evaluator did not return a decision for a valid observation."
	):
		return
	var intercept := _find_action(decision, AIAction.Intent.INTERCEPT)
	var attack := _find_action(decision, AIAction.Intent.RETURN)
	var jump := _find_action(resource_decision, AIAction.Intent.JUMP_INTERCEPT)
	var dash := _find_action(resource_decision, AIAction.Intent.DASH_INTERCEPT)
	if not _expect(
		decision.selected_action.intent == AIAction.Intent.INTERCEPT
		and repeated_decision.selected_action.intent == decision.selected_action.intent
		and intercept != null
		and attack != null
		and intercept.eligible
		and attack.eligible
		and is_equal_approx(intercept.score, attack.score)
		and intercept.reason == "approach_nearest_predicted_balloon_point"
		and decision.candidates.size() == 6,
		"Eligible actions were not scored deterministically with the documented tie-break."
	):
		return
	for index in range(decision.candidates.size()):
		if not _expect(
			decision.candidates[index].intent == repeated_decision.candidates[index].intent
			and is_equal_approx(
				decision.candidates[index].score,
				repeated_decision.candidates[index].score
			)
			and decision.candidates[index].reason == repeated_decision.candidates[index].reason,
			"Repeated evaluation changed the score or reason for candidate %s."
				% decision.candidates[index].intent_id
		):
			return
	if not _expect(
		jump != null
		and jump.eligible
		and jump.to_player_command().held_actions.has(PlayerActionCatalog.ACTION_JUMP)
		and jump.to_player_command().just_pressed_actions.has(PlayerActionCatalog.ACTION_JUMP)
		and dash != null
		and dash.eligible
		and dash.to_player_command().just_pressed_actions.has(PlayerActionCatalog.ACTION_DASH),
		"Eligible jump/dash candidates did not produce the shared command edges."
	):
		return

	balloon.linear_velocity = Vector2(0.0, 40.0)
	var configured_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var configured_prediction := _prediction_for(configured_observation)
	var style_prediction := _tie_prediction_for(configured_observation)
	var player_position_before := player_2.global_position
	var player_velocity_before := player_2.velocity
	var balloon_position_before := balloon.global_position
	var balloon_velocity_before := balloon.linear_velocity
	var difficulty_jump_scores: Array[float] = []
	for difficulty: AIConfiguration.Difficulty in [
		AIConfiguration.Difficulty.EASY,
		AIConfiguration.Difficulty.NORMAL,
		AIConfiguration.Difficulty.HARD,
		AIConfiguration.Difficulty.EXPERT,
	]:
		var configuration := AIConfiguration.new()
		configuration.difficulty = difficulty
		var configured_decision: AIDecision = UtilityEvaluator.evaluate(
			configured_observation,
			configured_prediction,
			configuration
		)
		difficulty_jump_scores.append(
			_find_action(configured_decision, AIAction.Intent.JUMP_INTERCEPT).score
		)
	var difficulty_profiles_are_ordered := (
		difficulty_jump_scores[0] < difficulty_jump_scores[1]
		and difficulty_jump_scores[1] < difficulty_jump_scores[2]
		and difficulty_jump_scores[2] < difficulty_jump_scores[3]
	)
	if not _expect(
		difficulty_profiles_are_ordered,
		"Difficulty did not change strategic resource-use priorities."
	):
		return

	var defensive_configuration := AIConfiguration.new()
	defensive_configuration.play_style = AIConfiguration.PlayStyle.DEFENSIVE
	var defensive_decision: AIDecision = UtilityEvaluator.evaluate(
		configured_observation,
		style_prediction,
		defensive_configuration
	)
	var balanced_configuration := AIConfiguration.new()
	var balanced_decision: AIDecision = UtilityEvaluator.evaluate(
		configured_observation,
		style_prediction,
		balanced_configuration
	)
	var aggressive_configuration := AIConfiguration.new()
	aggressive_configuration.play_style = AIConfiguration.PlayStyle.AGGRESSIVE
	var aggressive_decision: AIDecision = UtilityEvaluator.evaluate(
		configured_observation,
		style_prediction,
		aggressive_configuration
	)
	var adaptive_configuration := AIConfiguration.new()
	adaptive_configuration.play_style = AIConfiguration.PlayStyle.ADAPTIVE
	var adaptive_decision: AIDecision = UtilityEvaluator.evaluate(
		configured_observation,
		style_prediction,
		adaptive_configuration
	)
	var adaptive_matches_balanced := (
		adaptive_decision.selected_action.intent
		== balanced_decision.selected_action.intent
	)
	for index in range(balanced_decision.candidates.size()):
		adaptive_matches_balanced = adaptive_matches_balanced and is_equal_approx(
			balanced_decision.candidates[index].score,
			adaptive_decision.candidates[index].score
		)
	if not _expect(
		defensive_decision.selected_action.intent == AIAction.Intent.INTERCEPT
		and balanced_decision.selected_action.intent == AIAction.Intent.RETURN
		and aggressive_decision.selected_action.intent == AIAction.Intent.RETURN
		and adaptive_matches_balanced
		and player_2.global_position == player_position_before
		and player_2.velocity == player_velocity_before
		and balloon.global_position == balloon_position_before
		and balloon.linear_velocity == balloon_velocity_before,
		"Play styles did not adjust priorities as documented or altered gameplay physics."
	):
		return

	var uncertain_prediction := AITrajectoryPrediction.new(
		PackedVector2Array([observation.balloon_position]),
		PackedFloat32Array([0.0]),
		AITrajectoryPrediction.Status.UNCERTAIN,
		"test_intercept_outside_prediction",
		1.0 / float(Engine.physics_ticks_per_second)
	)
	var missed_intercept_decision: AIDecision = UtilityEvaluator.evaluate(
		observation,
		uncertain_prediction
	)
	var missed_intercept := _find_action(
		missed_intercept_decision,
		AIAction.Intent.INTERCEPT
	)
	if not _expect(
		missed_intercept_decision.selected_action.intent == AIAction.Intent.RECOVER
		and missed_intercept != null
		and not missed_intercept.eligible
		and missed_intercept.reason == "trajectory_uncertain",
		"Utility policy forced a contact action when interception could not be estimated."
	):
		return

	manager.set_next_server(player_1)
	var opponent_turn_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var opponent_turn_decision: AIDecision = UtilityEvaluator.evaluate(
		opponent_turn_observation,
		_prediction_for(opponent_turn_observation)
	)
	for intent: AIAction.Intent in [
		AIAction.Intent.INTERCEPT,
		AIAction.Intent.RETURN,
		AIAction.Intent.JUMP_INTERCEPT,
		AIAction.Intent.DASH_INTERCEPT,
	]:
		var candidate := _find_action(opponent_turn_decision, intent)
		if not _expect(
			candidate != null
			and not candidate.eligible
			and is_zero_approx(candidate.score)
			and candidate.reason == "opponent_has_turn",
			"Contact candidate %s was scored while P1 owned the turn." % candidate.intent_id
		):
			return

	manager.accepting_gameplay_input = false
	var inactive_input_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var inactive_input_decision: AIDecision = UtilityEvaluator.evaluate(
		inactive_input_observation,
		_prediction_for(inactive_input_observation)
	)
	var inactive_intercept := _find_action(
		inactive_input_decision,
		AIAction.Intent.INTERCEPT
	)
	var inactive_recovery := _find_action(inactive_input_decision, AIAction.Intent.RECOVER)
	if not _expect(
		inactive_input_decision.selected_action.intent == AIAction.Intent.WAIT
		and inactive_input_decision.selected_action.reason == "gameplay_input_unavailable"
		and inactive_intercept != null
		and not inactive_intercept.eligible
		and inactive_intercept.reason == "gameplay_input_unavailable"
		and inactive_recovery != null
		and not inactive_recovery.eligible,
		"Utility evaluator produced gameplay intent while match input was unavailable."
	):
		return
	manager.accepting_gameplay_input = true

	balloon.reset_round(Vector2(80.0, 48.0), true)
	balloon.arm_for_serve()
	manager.set_next_server(player_2)
	var serve_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var serve_prediction := AITrajectoryPredictor.predict(serve_observation, balloon)
	var serve_decision: AIDecision = UtilityEvaluator.evaluate(serve_observation, serve_prediction)
	if not _expect(
		serve_prediction.status == AITrajectoryPrediction.Status.STATIONARY
		and serve_decision.selected_action.intent == AIAction.Intent.JUMP_INTERCEPT
		and _find_action(serve_decision, AIAction.Intent.INTERCEPT).eligible,
		"Utility policy did not jump to contact the stationary balloon on its own serve."
	):
		return

	print("Utility scores, difficulty/style, turn filters, serve contact, missed interception, jump, and dash verified.")
	main_scene.queue_free()
	await process_frame
	quit()
