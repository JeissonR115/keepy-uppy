class_name AIUtilityEvaluator
extends RefCounted

const WAIT_SCORE := 0.0
const WAIT_BLOCKED_SCORE := 100.0
const RECOVER_BASE_SCORE := 15.0
const RECOVER_DISTANCE_FACTOR := 0.1
const INTERCEPT_BASE_SCORE := 100.0
const JUMP_TARGET_HEIGHT := 18.0
const JUMP_TARGET_PRIORITY_BONUS := 20.0
const DASH_TARGET_DISTANCE := 48.0
const HORIZONTAL_DEAD_ZONE := 4.0


static func evaluate(
	observation: AIObservation,
	prediction: AITrajectoryPrediction,
	configuration: AIConfiguration = null,
	opponent_estimate: AIOpponentEstimate = null
) -> AIDecision:
	if observation == null:
		push_error("Cannot evaluate AI actions without a current observation.")
		return null

	var active_configuration := (
		configuration
		if configuration != null
		else AIConfiguration.new()
	)
	var candidates: Array[AIAction] = []
	var input_constraint := _gameplay_input_constraint(observation)
	var contact_constraint := _contact_constraint(observation, prediction, input_constraint)
	var gameplay_is_active := input_constraint.is_empty()
	var player_position := _controlled_player_position(observation)
	var wait_reason := input_constraint
	if wait_reason.is_empty():
		wait_reason = (
			"waiting_for_first_touch"
			if observation.balloon_waiting_for_first_touch
			else "hold_position"
		)

	candidates.append(AIAction.new(
		AIAction.Intent.WAIT,
		WAIT_SCORE if gameplay_is_active else WAIT_BLOCKED_SCORE,
		wait_reason,
		true
	))

	if gameplay_is_active and not observation.balloon_waiting_for_first_touch:
		var recovery_target_x := clampf(
			_recovery_target_x(observation),
			observation.arena_playable_bounds.position.x + observation.arena_safe_margin.x,
			observation.arena_playable_bounds.end.x - observation.arena_safe_margin.x
		)
		var home_offset := recovery_target_x - player_position.x
		var recovery_axis := _horizontal_axis(home_offset)
		var recovery_score := maxf(
			0.0,
			RECOVER_BASE_SCORE
			+ active_configuration.recovery_bonus(opponent_estimate)
			- absf(home_offset) * RECOVER_DISTANCE_FACTOR
		)
		candidates.append(AIAction.new(
			AIAction.Intent.RECOVER,
			recovery_score,
			_recovery_reason(observation, recovery_axis),
			true,
			recovery_axis
		))
	else:
		candidates.append(_ineligible_action(
			AIAction.Intent.RECOVER,
			input_constraint if not gameplay_is_active else "waiting_for_first_touch"
		))

	if not contact_constraint.is_empty():
		for intent: AIAction.Intent in [
			AIAction.Intent.INTERCEPT,
			AIAction.Intent.RETURN,
			AIAction.Intent.JUMP_INTERCEPT,
			AIAction.Intent.DASH_INTERCEPT,
		]:
			candidates.append(_ineligible_action(intent, contact_constraint))
		return AIDecision.new(_select_best(candidates), candidates)

	var intercept_target := _select_intercept_target(
		observation,
		prediction,
		active_configuration
	)
	var target_distance := player_position.distance_to(intercept_target)
	var approach_score := maxf(0.0, INTERCEPT_BASE_SCORE - target_distance)
	var horizontal_axis := _horizontal_axis(intercept_target.x - player_position.x)
	candidates.append(AIAction.new(
		AIAction.Intent.INTERCEPT,
		approach_score,
		"approach_nearest_predicted_balloon_point",
		true,
		horizontal_axis
	))
	candidates.append(AIAction.new(
		AIAction.Intent.RETURN,
		approach_score
		+ (
			active_configuration.return_descent_bonus()
			if observation.balloon_velocity.y > 0.0
			else 0.0
		)
		+ active_configuration.adaptive_return_bonus(opponent_estimate),
		"position_for_in_turn_return",
		true,
		horizontal_axis
	))

	var jump_constraint := _jump_constraint(observation, intercept_target)
	if jump_constraint.is_empty():
		var jump_target_bonus := (
			JUMP_TARGET_PRIORITY_BONUS
			if intercept_target.y < player_position.y - JUMP_TARGET_HEIGHT
			else 0.0
		)
		candidates.append(AIAction.new(
			AIAction.Intent.JUMP_INTERCEPT,
			maxf(
				0.0,
				approach_score
				+ jump_target_bonus
				- active_configuration.resource_action_cost(opponent_estimate)
			),
			"jump_available_for_elevated_intercept",
			true,
			horizontal_axis,
			0.0,
			true,
			true
		))
	else:
		candidates.append(_ineligible_action(AIAction.Intent.JUMP_INTERCEPT, jump_constraint))

	var dash_constraint := _dash_constraint(observation, target_distance)
	if dash_constraint.is_empty():
		var dash_axis := _vertical_axis(intercept_target.y - player_position.y)
		var dash_score := maxf(
			0.0,
			approach_score
			- active_configuration.resource_action_cost(opponent_estimate)
			+ minf(target_distance * 0.05, 15.0)
		)
		candidates.append(AIAction.new(
			AIAction.Intent.DASH_INTERCEPT,
			dash_score,
			"dash_available_for_distant_intercept",
			true,
			horizontal_axis,
			dash_axis,
			false,
			false,
			true
		))
	else:
		candidates.append(_ineligible_action(AIAction.Intent.DASH_INTERCEPT, dash_constraint))

	return AIDecision.new(_select_best(candidates), candidates)


static func _gameplay_input_constraint(observation: AIObservation) -> String:
	if not ["human_vs_ai", "offline_episode"].has(observation.match_mode):
		return "human_vs_ai_mode_required"
	if not [
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.PLAYER_TWO_PREFIX,
	].has(observation.controlled_player_id):
		return "unsupported_controlled_player"
	if observation.match_state != "active" or not observation.accepting_gameplay_input:
		return "gameplay_input_unavailable"
	return ""


static func _contact_constraint(
	observation: AIObservation,
	prediction: AITrajectoryPrediction,
	input_constraint: String
) -> String:
	if not input_constraint.is_empty():
		return input_constraint
	if observation.expected_balloon_player_id != observation.controlled_player_id:
		return "opponent_has_turn"
	if not observation.balloon_player_contacts_armed:
		return "balloon_contacts_not_armed"
	var prediction_is_usable := (
		prediction != null
		and (
			prediction.status == AITrajectoryPrediction.Status.COMPLETE
			or (
				observation.balloon_waiting_for_first_touch
				and prediction.status == AITrajectoryPrediction.Status.STATIONARY
			)
		)
	)
	if (
		not prediction_is_usable
		or prediction.positions.size() < 2
	):
		return "trajectory_uncertain"
	return ""


static func _jump_constraint(observation: AIObservation, target: Vector2) -> String:
	if not _controlled_player_is_on_floor(observation):
		return "player_not_grounded"
	if _controlled_player_jump_blocked(observation):
		return "jump_release_required"
	if target.y >= _controlled_player_position(observation).y - JUMP_TARGET_HEIGHT:
		return "jump_not_needed_for_target"
	return ""


static func _dash_constraint(observation: AIObservation, target_distance: float) -> String:
	if _controlled_player_is_dashing(observation):
		return "dash_already_active"
	if not _controlled_player_dash_available(observation):
		return "dash_unavailable"
	if _controlled_player_dash_cooldown(observation) > 0.0:
		return "dash_cooldown"
	if target_distance <= DASH_TARGET_DISTANCE:
		return "dash_not_needed_for_target"
	return ""


static func _select_intercept_target(
	observation: AIObservation,
	prediction: AITrajectoryPrediction,
	configuration: AIConfiguration
) -> Vector2:
	var positions := prediction.positions
	var sample_times := prediction.sample_times
	var best_position := positions[1]
	var best_cost := INF
	for sample_index in range(1, positions.size()):
		var distance := _controlled_player_position(observation).distance_to(
			positions[sample_index]
		)
		var time_cost := (
			sample_times[sample_index] * configuration.target_time_cost()
			if sample_index < sample_times.size()
			else 0.0
		)
		var total_cost := distance + time_cost
		if total_cost < best_cost:
			best_cost = total_cost
			best_position = positions[sample_index]
	best_position.x = clampf(
		best_position.x,
		observation.arena_playable_bounds.position.x + observation.arena_safe_margin.x,
		observation.arena_playable_bounds.end.x - observation.arena_safe_margin.x
	)
	return best_position


static func _horizontal_axis(offset: float) -> float:
	if absf(offset) <= HORIZONTAL_DEAD_ZONE:
		return 0.0
	return signf(offset)


static func _vertical_axis(offset: float) -> float:
	if absf(offset) <= HORIZONTAL_DEAD_ZONE:
		return 0.0
	return signf(offset)


static func _recovery_target_x(observation: AIObservation) -> float:
	if observation.expected_balloon_player_id == observation.controlled_player_id:
		return _controlled_player_spawn(observation).x
	var left_bound := (
		observation.arena_playable_bounds.position.x + observation.arena_safe_margin.x
	)
	var right_bound := (
		observation.arena_playable_bounds.end.x - observation.arena_safe_margin.x
	)
	var away_direction := signf(
		_controlled_player_position(observation).x - observation.balloon_position.x
	)
	if is_zero_approx(away_direction):
		var arena_midpoint := observation.arena_playable_bounds.get_center().x
		away_direction = (
			1.0
			if _controlled_player_position(observation).x >= arena_midpoint
			else -1.0
		)
	return right_bound if away_direction > 0.0 else left_bound


static func _recovery_reason(observation: AIObservation, recovery_axis: float) -> String:
	if is_zero_approx(recovery_axis):
		return "safe_recovery_position_reached"
	if observation.expected_balloon_player_id == observation.controlled_player_id:
		return "return_to_controlled_player_recovery_position"
	return "retreat_from_opponent_turn_balloon"


static func _controlled_player_position(observation: AIObservation) -> Vector2:
	return (
		observation.player_1_position
		if observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else observation.player_2_position
	)


static func _controlled_player_spawn(observation: AIObservation) -> Vector2:
	return (
		observation.arena_player_1_spawn
		if observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else observation.arena_player_2_spawn
	)


static func _controlled_player_is_on_floor(observation: AIObservation) -> bool:
	return (
		observation.player_1_is_on_floor
		if observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else observation.player_2_is_on_floor
	)


static func _controlled_player_jump_blocked(observation: AIObservation) -> bool:
	return (
		observation.player_1_jump_input_blocked_until_release
		if observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else observation.player_2_jump_input_blocked_until_release
	)


static func _controlled_player_is_dashing(observation: AIObservation) -> bool:
	return (
		observation.player_1_is_dashing
		if observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else observation.player_2_is_dashing
	)


static func _controlled_player_dash_available(observation: AIObservation) -> bool:
	return (
		observation.player_1_dash_available
		if observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else observation.player_2_dash_available
	)


static func _controlled_player_dash_cooldown(observation: AIObservation) -> float:
	return (
		observation.player_1_dash_cooldown_timer
		if observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else observation.player_2_dash_cooldown_timer
	)


static func _ineligible_action(intent: AIAction.Intent, reason: String) -> AIAction:
	return AIAction.new(intent, 0.0, reason, false)


static func _select_best(candidates: Array[AIAction]) -> AIAction:
	var selected: AIAction
	for candidate: AIAction in candidates:
		if not candidate.eligible:
			continue
		if (
			selected == null
			or candidate.score > selected.score
			or (
				is_equal_approx(candidate.score, selected.score)
				and candidate.intent < selected.intent
			)
		):
			selected = candidate
	return selected
