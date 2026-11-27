class_name AIController
extends Node

const DECISION_INTERVAL_SECONDS := 0.05
const DASHBOARD_TELEMETRY_INTERVAL_SECONDS := 0.1

@export var configuration: AIConfiguration = AIConfiguration.new()
@export var dashboard_telemetry_enabled: bool = false

var enabled: bool = false
var decision_count: int = 0
var last_decision_latency_usec: int = 0
var last_observation: AIObservation
var last_prediction: AITrajectoryPrediction
var last_decision: AIDecision
var last_opponent_estimate: AIOpponentEstimate
var last_navigation_route: Dictionary = {}
var active_episode_record: AIEpisodeRecord
var last_completed_episode_record: AIEpisodeRecord

var _player_1: PlayerController
var _player_2: PlayerController
var _balloon: BalloonController
var _match_manager: MatchManager
var _level_manager: LevelManager
var _navigation_map: AINavigationMap
var _navigation_map_arena_id: String = ""
var _path_progress := AIPathProgressTracker.new()
var _previous_transition_id: String = ""
var _command_source := PlayerCommandInputSource.new()
var _opponent_memory := AIOpponentMemory.new()
var _dashboard_telemetry: AIDashboardTelemetry
var _decision_elapsed: float = 0.0
var _dashboard_telemetry_elapsed: float = 0.0
var _previous_intent: AIAction.Intent = AIAction.Intent.WAIT


func _ready() -> void:
	_player_1 = get_parent().get_node("Player1")
	_player_2 = get_parent().get_node("Player2")
	_balloon = get_parent().get_node("Balloon")
	_match_manager = get_parent().get_node("MatchManager")
	_level_manager = get_parent().get_node("LevelManager")
	_match_manager.round_started.connect(_reset_policy_state)
	_match_manager.coin_toss_completed.connect(_on_new_match_started)
	_match_manager.balloon_turn_changed.connect(_on_balloon_turn_changed)
	_match_manager.match_ended.connect(_on_match_ended)


func activate() -> bool:
	if _match_manager.match_mode != MatchManager.MatchMode.HUMAN_VS_AI:
		push_error("AI controller requires human-versus-AI match mode.")
		return false
	if not _player_2.set_ai_input_source(_command_source):
		return false
	_update_dashboard_telemetry_state()
	enabled = true
	_opponent_memory.reset()
	last_opponent_estimate = _opponent_memory.estimate()
	_reset_policy_state(-1, null)
	return true


func deactivate() -> void:
	enabled = false
	_command_source.reset()
	_stop_dashboard_telemetry()
	if active_episode_record != null:
		push_error("AI controller was deactivated before its recorded episode completed.")
		active_episode_record = null
	_opponent_memory.reset()
	last_opponent_estimate = _opponent_memory.estimate()
	_reset_policy_state(-1, null)


func begin_episode_record() -> bool:
	if (
		active_episode_record != null
		or not enabled
		or _match_manager.match_mode != MatchManager.MatchMode.HUMAN_VS_AI
		or _match_manager.match_state != MatchManager.MatchState.ACTIVE
		or _match_manager.active_episode_seed < 0
	):
		push_error("Episode recording requires an active seeded human-versus-AI match.")
		return false
	var observation := _capture_observation()
	if observation == null:
		return false
	var record := AIEpisodeRecord.new()
	if not record.capture_start(
		_match_manager.active_episode_seed,
		observation,
		configuration
	):
		return false
	active_episode_record = record
	last_completed_episode_record = null
	return true


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if (
		_match_manager.match_state != MatchManager.MatchState.ACTIVE
		or not _match_manager.accepting_gameplay_input
	):
		_command_source.reset()
		_decision_elapsed = 0.0
		_previous_intent = AIAction.Intent.WAIT
		_update_dashboard_telemetry(delta, "paused")
		return

	_decision_elapsed += delta
	if _decision_elapsed >= DECISION_INTERVAL_SECONDS:
		_decision_elapsed = fmod(_decision_elapsed, DECISION_INTERVAL_SECONDS)
		_evaluate_current_state()
	_update_dashboard_telemetry(delta, "active")


func _evaluate_current_state() -> void:
	var started_at_usec := Time.get_ticks_usec()
	var observation := _capture_observation()
	if observation == null:
		_command_source.reset()
		_previous_intent = AIAction.Intent.WAIT
		push_error("AI controller could not capture a valid match observation.")
		return
	var prediction := AITrajectoryPredictor.predict(observation, _balloon)
	if prediction == null:
		_command_source.reset()
		_previous_intent = AIAction.Intent.WAIT
		push_error("AI controller could not predict a balloon trajectory.")
		return
	_opponent_memory.observe(observation)
	var opponent_estimate := _opponent_memory.estimate()
	var navigation_map := _get_navigation_map()
	var invalid_edge_ids := _path_progress.invalid_edges(decision_count)
	var decision := AIUtilityEvaluator.evaluate(
		observation,
		prediction,
		configuration,
		opponent_estimate,
		navigation_map,
		invalid_edge_ids,
		_match_manager.get_ai_downward_risk_snapshot(_player_2)
	)
	if decision == null or decision.selected_action == null:
		_command_source.reset()
		_previous_intent = AIAction.Intent.WAIT
		push_error("AI controller could not produce an eligible action.")
		return

	var action := decision.selected_action
	var command := action.to_player_command()
	var route: Dictionary = decision.navigation_route
	var route_transitions: Array = route.get("transitions", [])
	if not route_transitions.is_empty():
		var transition: Dictionary = route_transitions[0]
		var next_surface := navigation_map.get_surface_by_id(transition.get("to", ""))
		if next_surface != null:
			var route_target := Vector2((next_surface.left + next_surface.right) * 0.5, next_surface.top)
			command = AINavigationPlanner.command_for_transition(transition, _controlled_player_position(observation), route_target)
			var transition_id := String(transition.get("id", ""))
			if transition_id == _previous_transition_id:
				match String(transition.get("action", "")):
					"jump", "wall_jump", "drop":
						command.just_pressed_actions.erase(PlayerActionCatalog.ACTION_JUMP)
					"dash":
						command.just_pressed_actions.erase(PlayerActionCatalog.ACTION_DASH)
			_previous_transition_id = transition_id
			_path_progress.observe(
				String(transition.get("id", "")),
				_controlled_player_position(observation),
				route_target,
				decision_count
			)
	else:
		_previous_transition_id = ""
		_path_progress.clear_active_edge()
	if action.intent == _previous_intent:
		if action.jump_pressed:
			command.just_pressed_actions.erase(PlayerActionCatalog.ACTION_JUMP)
		if action.dash_pressed:
			command.just_pressed_actions.erase(PlayerActionCatalog.ACTION_DASH)
	_command_source.submit(command)
	if active_episode_record != null:
		active_episode_record.append_decision(observation, action, command)
	_previous_intent = action.intent
	last_observation = observation
	last_prediction = prediction
	last_decision = decision
	last_opponent_estimate = opponent_estimate
	last_navigation_route = route.duplicate(true)
	last_decision_latency_usec = Time.get_ticks_usec() - started_at_usec
	decision_count += 1


func _reset_policy_state(_round_number: int, _server: CharacterBody2D) -> void:
	_command_source.reset()
	_decision_elapsed = 0.0
	_previous_intent = AIAction.Intent.WAIT
	last_observation = null
	last_prediction = null
	last_decision = null
	last_decision_latency_usec = 0
	last_navigation_route.clear()
	_path_progress.reset()
	_previous_transition_id = ""
	_dashboard_telemetry_elapsed = 0.0


func _on_balloon_turn_changed(_expected_player: CharacterBody2D) -> void:
	if enabled:
		_reset_policy_state(-1, null)


func _on_match_ended(_winner: CharacterBody2D) -> void:
	_command_source.reset()
	_previous_intent = AIAction.Intent.WAIT
	if active_episode_record != null:
		if active_episode_record.complete_from(_match_manager):
			last_completed_episode_record = active_episode_record
		active_episode_record = null
	_opponent_memory.reset()
	last_opponent_estimate = _opponent_memory.estimate()
	enabled = false
	_stop_dashboard_telemetry()


func _on_new_match_started(_result: String, _first_server: CharacterBody2D) -> void:
	if active_episode_record != null:
		push_error("New match began before the recorded episode reached a terminal result.")
		active_episode_record = null
	_opponent_memory.reset()
	last_opponent_estimate = _opponent_memory.estimate()


func _capture_observation() -> AIObservation:
	return AIObservation.capture(
		_player_1,
		_player_2,
		_balloon,
		_match_manager,
		_level_manager.get_selected_arena()
	)


func _get_navigation_map() -> AINavigationMap:
	var arena := _level_manager.get_selected_arena()
	if arena == null:
		_navigation_map = null
		_navigation_map_arena_id = ""
		return null
	if _navigation_map == null or _navigation_map_arena_id != arena.id:
		_path_progress.reset()
		_previous_transition_id = ""
		last_navigation_route.clear()
		_navigation_map = AINavigationMap.build(arena)
		_navigation_map_arena_id = arena.id
	return _navigation_map


func _controlled_player_position(observation: AIObservation) -> Vector2:
	return observation.player_2_position if observation.controlled_player_id == PlayerActionCatalog.PLAYER_TWO_PREFIX else observation.player_1_position


func _update_dashboard_telemetry(delta: float, ai_status: String) -> void:
	if not dashboard_telemetry_enabled:
		_stop_dashboard_telemetry()
		return
	if _dashboard_telemetry == null:
		_update_dashboard_telemetry_state()
	if _dashboard_telemetry == null:
		return

	_dashboard_telemetry_elapsed += delta
	if _dashboard_telemetry_elapsed < DASHBOARD_TELEMETRY_INTERVAL_SECONDS:
		return
	_dashboard_telemetry_elapsed = fmod(
		_dashboard_telemetry_elapsed,
		DASHBOARD_TELEMETRY_INTERVAL_SECONDS
	)
	_dashboard_telemetry.publish_snapshot(
		_capture_observation(),
		last_observation,
		last_decision,
		last_prediction,
		last_opponent_estimate,
		configuration,
		ai_status,
		decision_count > 0 and last_decision != null,
		last_decision_latency_usec
	)


func _update_dashboard_telemetry_state() -> void:
	if not dashboard_telemetry_enabled or _dashboard_telemetry != null:
		return
	_dashboard_telemetry = AIDashboardTelemetry.new()
	if not _dashboard_telemetry.start():
		return
	_dashboard_telemetry_elapsed = 0.0


func _stop_dashboard_telemetry() -> void:
	if _dashboard_telemetry == null:
		return
	_dashboard_telemetry.stop()
	_dashboard_telemetry = null
	_dashboard_telemetry_elapsed = 0.0


func _exit_tree() -> void:
	_stop_dashboard_telemetry()
