extends SceneTree

const UtilityEvaluator = preload("res://src/models/ai/ai_utility_evaluator.gd")
const NavigationMap = preload("res://src/models/ai/ai_navigation_map.gd")
const NavigationSurface = preload("res://src/models/ai/ai_navigation_surface.gd")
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
	if not _test_reachability_ranked_intercepts(observation):
		return
	var decision: AIDecision = UtilityEvaluator.evaluate(observation, prediction)
	manager.downward_warning_player = player_2
	balloon.start_downward_warning(Color.WHITE)
	manager.consecutive_downward_fault_player = player_2
	manager.consecutive_downward_fault_count = 1
	var risk_snapshot := manager.get_ai_downward_risk_snapshot(player_2)
	var risk_decision := UtilityEvaluator.evaluate(observation, prediction, null, null, null, {}, risk_snapshot)
	if not _expect(
		risk_snapshot.controlled_player_warning_active
		and risk_snapshot.prior_consecutive_fault_count == 1
		and risk_snapshot.future_contact_result_is_estimate
		and is_equal_approx(
			_find_action(risk_decision, AIAction.Intent.INTERCEPT).score,
			_find_action(decision, AIAction.Intent.INTERCEPT).score - 8.0
		),
		"Authoritative downward-risk snapshot did not adjust utility as an uncertain estimate."
	):
		return
	manager.downward_warning_player = null
	balloon.clear_downward_warning()
	manager.consecutive_downward_fault_player = null
	manager.consecutive_downward_fault_count = 0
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
		and intercept.reason == "approach_lowest_cost_reachable_balloon_point"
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
	if not _expect(
		defensive_configuration.navigation_hazard_cost() > aggressive_configuration.navigation_hazard_cost()
		and defensive_configuration.route_anticipation_weight() > aggressive_configuration.route_anticipation_weight(),
		"Defensive/aggressive styles did not change route risk and anticipation priorities."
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
	var off_turn_map := NavigationMap.new()
	off_turn_map.available = true
	off_turn_map.arena_id = opponent_turn_observation.arena_id
	off_turn_map.surfaces = [NavigationSurface.new("arena_floor", NavigationSurface.Role.SOLID, 0.0, 320.0, 152.0)]
	var route_reposition_decision := UtilityEvaluator.evaluate(
		opponent_turn_observation,
		_prediction_for(opponent_turn_observation),
		null,
		null,
		off_turn_map
	)
	var route_recovery := _find_action(route_reposition_decision, AIAction.Intent.RECOVER)
	if not _expect(
		route_reposition_decision.navigation_route.get("reachable", false)
		and route_reposition_decision.selected_action.intent == AIAction.Intent.RECOVER
		and route_recovery.reason == "route_aware_future_recovery_position"
		and route_recovery.horizontal < 0.0,
		"Off-turn CPU did not reposition toward a route-feasible future recovery zone."
	):
		return
	for intent: AIAction.Intent in [AIAction.Intent.INTERCEPT, AIAction.Intent.RETURN, AIAction.Intent.JUMP_INTERCEPT, AIAction.Intent.DASH_INTERCEPT]:
		var off_turn_candidate := _find_action(route_reposition_decision, intent)
		if not _expect(off_turn_candidate != null and not off_turn_candidate.eligible, "Off-turn navigation enabled a contact action."):
			return
	var distant_recovery_prediction := AITrajectoryPrediction.new(
		PackedVector2Array([
			opponent_turn_observation.balloon_position,
			Vector2(48.0, 80.0),
			Vector2(64.0, 100.0),
		]),
		PackedFloat32Array([0.0, 0.5, 1.0]),
		AITrajectoryPrediction.Status.COMPLETE,
		"distant_off_turn_recovery",
		1.0 / float(Engine.physics_ticks_per_second)
	)
	var distant_recovery_decision := UtilityEvaluator.evaluate(
		opponent_turn_observation,
		distant_recovery_prediction,
		null,
		null,
		off_turn_map
	)
	var distant_recovery := _find_action(
		distant_recovery_decision,
		AIAction.Intent.RECOVER
	)
	if not _expect(
		distant_recovery_decision.navigation_route.get("reachable", false)
		and distant_recovery != null
		and distant_recovery_decision.navigation_route.target.x <= 64.0
		and distant_recovery.horizontal < 0.0
		and distant_recovery.reason == "route_aware_future_recovery_position",
		"Off-turn CPU did not move toward a distant reachable balloon recovery zone."
	):
		return
	for intent: AIAction.Intent in [
		AIAction.Intent.INTERCEPT,
		AIAction.Intent.RETURN,
		AIAction.Intent.JUMP_INTERCEPT,
		AIAction.Intent.DASH_INTERCEPT,
	]:
		var distant_contact_candidate := _find_action(distant_recovery_decision, intent)
		if not _expect(
			distant_contact_candidate != null and not distant_contact_candidate.eligible,
			"Distant off-turn recovery enabled contact intent."
		):
			return

	var elevated_recovery_map := NavigationMap.new()
	elevated_recovery_map.available = true
	elevated_recovery_map.arena_id = opponent_turn_observation.arena_id
	elevated_recovery_map.surfaces = [
		NavigationSurface.new("floor", NavigationSurface.Role.SOLID, 0.0, 320.0, 152.0),
		NavigationSurface.new("elevated", NavigationSurface.Role.ONE_WAY, 100.0, 200.0, 72.0),
	]
	elevated_recovery_map.transitions = [{
		"id": "floor-to-elevated",
		"from": "floor",
		"to": "elevated",
		"action": "jump",
		"estimated_distance": 60.0,
		"validated": true,
	}]
	var elevated_recovery_prediction := AITrajectoryPrediction.new(
		PackedVector2Array([
			opponent_turn_observation.balloon_position,
			Vector2(150.0, 72.0),
			Vector2(160.0, 74.0),
		]),
		PackedFloat32Array([0.0, 0.5, 1.0]),
		AITrajectoryPrediction.Status.COMPLETE,
		"elevated_recovery_zone",
		1.0 / float(Engine.physics_ticks_per_second)
	)
	var elevated_recovery_decision := UtilityEvaluator.evaluate(
		opponent_turn_observation,
		elevated_recovery_prediction,
		null,
		null,
		elevated_recovery_map
	)
	var elevated_recovery := _find_action(
		elevated_recovery_decision,
		AIAction.Intent.RECOVER
	)
	if not _expect(
		elevated_recovery_decision.navigation_route.get("reachable", false)
		and elevated_recovery != null
		and elevated_recovery_decision.navigation_route.target.y < 80.0
		and elevated_recovery.horizontal < 0.0,
		"Recovery scoring ignored the reachable support position closest to the future balloon path."
	):
		return
	var uncertain_off_turn_prediction := AITrajectoryPrediction.new(
		PackedVector2Array([opponent_turn_observation.balloon_position]),
		PackedFloat32Array([0.0]),
		AITrajectoryPrediction.Status.UNCERTAIN,
		"uncertain_off_turn_path",
		1.0 / float(Engine.physics_ticks_per_second)
	)
	var uncertain_off_turn_decision := UtilityEvaluator.evaluate(
		opponent_turn_observation,
		uncertain_off_turn_prediction,
		null,
		null,
		off_turn_map
	)
	var uncertain_off_turn_recovery := _find_action(
		uncertain_off_turn_decision,
		AIAction.Intent.RECOVER
	)
	if not _expect(
		uncertain_off_turn_recovery != null
		and uncertain_off_turn_recovery.reason == "no_safe_reposition_route"
		and is_zero_approx(uncertain_off_turn_recovery.horizontal),
		"Uncertain off-turn trajectory did not fall back to neutral recovery."
	):
		return
	for intent: AIAction.Intent in [
		AIAction.Intent.INTERCEPT,
		AIAction.Intent.RETURN,
		AIAction.Intent.JUMP_INTERCEPT,
		AIAction.Intent.DASH_INTERCEPT,
	]:
		var uncertain_contact_candidate := _find_action(uncertain_off_turn_decision, intent)
		if not _expect(
			uncertain_contact_candidate != null and not uncertain_contact_candidate.eligible,
			"Uncertain off-turn trajectory enabled contact intent."
		):
			return

	var unavailable_navigation_map := NavigationMap.new()
	unavailable_navigation_map.arena_id = opponent_turn_observation.arena_id
	var unavailable_route_decision := UtilityEvaluator.evaluate(
		opponent_turn_observation,
		distant_recovery_prediction,
		null,
		null,
		unavailable_navigation_map
	)
	var unavailable_route_recovery := _find_action(
		unavailable_route_decision,
		AIAction.Intent.RECOVER
	)
	if not _expect(
		unavailable_route_recovery != null
		and unavailable_route_recovery.reason == "no_safe_reposition_route"
		and is_zero_approx(unavailable_route_recovery.horizontal),
		"Unavailable navigation did not use neutral off-turn recovery."
	):
		return

	var resource_limited_map := NavigationMap.new()
	resource_limited_map.available = true
	resource_limited_map.arena_id = opponent_turn_observation.arena_id
	resource_limited_map.surfaces = [
		NavigationSurface.new("right", NavigationSurface.Role.SOLID, 200.0, 320.0, 152.0),
		NavigationSurface.new("left", NavigationSurface.Role.SOLID, 0.0, 100.0, 152.0),
	]
	resource_limited_map.transitions = [{
		"id": "right-to-left-dash",
		"from": "right",
		"to": "left",
		"action": "dash",
		"estimated_distance": 40.0,
		"validated": true,
	}]
	player_2.dash_available = false
	var resource_limited_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		manager,
		level_manager.get_selected_arena()
	)
	var resource_limited_prediction := AITrajectoryPrediction.new(
		PackedVector2Array([
			resource_limited_observation.balloon_position,
			Vector2(48.0, 80.0),
		]),
		PackedFloat32Array([0.0, 0.5]),
		AITrajectoryPrediction.Status.COMPLETE,
		"resource_limited_off_turn_path",
		1.0 / float(Engine.physics_ticks_per_second)
	)
	var resource_limited_decision := UtilityEvaluator.evaluate(
		resource_limited_observation,
		resource_limited_prediction,
		null,
		null,
		resource_limited_map
	)
	var resource_limited_recovery := _find_action(
		resource_limited_decision,
		AIAction.Intent.RECOVER
	)
	if not _expect(
		resource_limited_recovery != null
		and resource_limited_recovery.reason == "route_aware_future_recovery_position"
		and resource_limited_recovery.horizontal < 0.0
		and resource_limited_decision.navigation_route.get("transitions", []).is_empty()
		and resource_limited_recovery.to_player_command().just_pressed_actions.is_empty(),
		"CPU attempted the unavailable dash route instead of moving safely along its current support."
	):
		return
	for intent: AIAction.Intent in [
		AIAction.Intent.INTERCEPT,
		AIAction.Intent.RETURN,
		AIAction.Intent.JUMP_INTERCEPT,
		AIAction.Intent.DASH_INTERCEPT,
	]:
		var resource_limited_contact := _find_action(resource_limited_decision, intent)
		if not _expect(
			resource_limited_contact != null and not resource_limited_contact.eligible,
			"Resource-limited off-turn route enabled contact intent."
		):
			return
	player_2.dash_available = true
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


func _test_reachability_ranked_intercepts(observation: AIObservation) -> bool:
	var position := observation.player_2_position
	var navigation := NavigationMap.new()
	navigation.arena_id = observation.arena_id
	navigation.available = true
	navigation.surfaces = [
		NavigationSurface.new("source", NavigationSurface.Role.SOLID, position.x - 10.0, position.x + 110.0, position.y),
		NavigationSurface.new("blocked_near", NavigationSurface.Role.SOLID, position.x + 18.0, position.x + 26.0, position.y - 20.0),
	]
	var samples := PackedVector2Array([
		observation.balloon_position,
		Vector2(position.x + 20.0, position.y - 20.0),
		Vector2(position.x + 90.0, position.y),
	])
	var prediction := AITrajectoryPrediction.new(
		samples,
		PackedFloat32Array([0.0, 0.1, 0.72]),
		AITrajectoryPrediction.Status.COMPLETE,
		"test_route_samples",
		1.0 / 60.0
	)
	var decision := UtilityEvaluator.evaluate(observation, prediction, null, null, navigation)
	if not _expect(
		decision.navigation_route.get("reachable", false)
		and decision.navigation_route.target.distance_to(samples[2]) < 0.1,
		"A nearest-but-unreachable sample beat an alternate route-feasible sample."
	):
		return false
	var missed := AITrajectoryPrediction.new(
		PackedVector2Array([observation.balloon_position, Vector2(position.x + 90.0, position.y)]),
		PackedFloat32Array([0.0, 0.1]),
		AITrajectoryPrediction.Status.COMPLETE,
		"missed_route_time",
		1.0 / 60.0
	)
	var fallback := UtilityEvaluator.evaluate(observation, missed, null, null, navigation)
	return _expect(
		fallback.selected_action.intent == AIAction.Intent.RECOVER
		and not fallback.navigation_route.get("reachable", true),
		"Missed route timing did not fall back to safe recovery."
	)
