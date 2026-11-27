class_name AIDashboardTelemetry
extends RefCounted

const HOST := "127.0.0.1"
const PORT := 8766
const SCHEMA_VERSION := 1
const MAX_DATAGRAM_BYTES := 1200
const MAX_PREDICTION_SAMPLES := 2
const MAX_CANDIDATES := 6
const MAX_TEXT_LENGTH := 20

var last_error: String:
	get:
		return _last_error

var _peer: PacketPeerUDP
var _session_id: String
var _sequence: int = 0
var _last_error: String = ""


func start() -> bool:
	if _peer != null:
		return true
	var peer := PacketPeerUDP.new()
	var error := peer.set_dest_address(HOST, PORT)
	if error != OK:
		peer.close()
		return _report_error("Could not configure loopback dashboard telemetry: %s" % error)
	_peer = peer
	_session_id = str(Time.get_ticks_usec())
	_sequence = 0
	_last_error = ""
	return true


func stop() -> void:
	if _peer == null:
		return
	_peer.close()
	_peer = null


func publish_snapshot(
	observation: AIObservation,
	decision_observation: AIObservation,
	decision: AIDecision,
	prediction: AITrajectoryPrediction,
	opponent_estimate: AIOpponentEstimate,
	configuration: AIConfiguration,
	ai_status: String,
	latency_available: bool,
	latency_usec: int
) -> bool:
	if _peer == null:
		return false
	if observation == null:
		return _report_error("Dashboard telemetry requires a valid observation.")

	var payload := _build_snapshot(
		observation,
		decision_observation,
		decision,
		prediction,
		opponent_estimate,
		configuration,
		ai_status,
		latency_available,
		latency_usec,
		_session_id,
		_sequence,
		Time.get_ticks_usec()
	)
	var packet := JSON.stringify(payload).to_utf8_buffer()
	if packet.size() > MAX_DATAGRAM_BYTES:
		return _report_error(
			"Dashboard telemetry snapshot exceeds the %d-byte limit." % MAX_DATAGRAM_BYTES
		)

	_sequence += 1
	var error := _peer.put_packet(packet)
	if error != OK:
		return _report_error("Could not send loopback dashboard telemetry: %s" % error)
	_last_error = ""
	return true


static func _build_snapshot(
	observation: AIObservation,
	decision_observation: AIObservation,
	decision: AIDecision,
	prediction: AITrajectoryPrediction,
	opponent_estimate: AIOpponentEstimate,
	configuration: AIConfiguration,
	ai_status: String,
	latency_available: bool,
	latency_usec: int,
	session_id: String,
	sequence: int,
	sent_at_usec: int
) -> Dictionary:
	var selected_action: AIAction
	if decision != null:
		selected_action = decision.selected_action
	var candidates: Array = []
	if decision != null:
		for candidate: AIAction in decision.candidates.slice(0, MAX_CANDIDATES):
			candidates.append([
				candidate.intent_id,
				snappedf(candidate.score, 0.01),
				candidate.eligible,
				_reason_code(candidate.reason),
			])

	var prediction_samples: Array = []
	if prediction != null:
		var positions := prediction.positions
		var sample_times := prediction.sample_times
		var sample_count := mini(positions.size(), MAX_PREDICTION_SAMPLES)
		for sample_number in range(sample_count):
			var source_index := (
				roundi(
					float(sample_number) * float(positions.size() - 1)
					/ float(maxi(sample_count - 1, 1))
				)
				if sample_count > 1
				else 0
			)
			prediction_samples.append([
				(
					snappedf(sample_times[source_index], 0.001)
					if source_index < sample_times.size()
					else null
				),
				_vector_to_array(positions[source_index]),
			])

	var current_action: Dictionary = {}
	var next_intent: Variant = null
	if selected_action != null:
		current_action = {
			"intent": selected_action.intent_id,
			"score": snappedf(selected_action.score, 0.01),
			"reason": _reason_code(selected_action.reason),
			"command": [
				selected_action.horizontal,
				selected_action.vertical,
				selected_action.jump_held,
				selected_action.jump_pressed,
				selected_action.dash_pressed,
			],
		}

	var estimate := _estimate_dictionary(opponent_estimate)
	var active_configuration := configuration if configuration != null else AIConfiguration.new()
	return {
		"v": SCHEMA_VERSION,
		"sid": session_id,
		"seq": sequence,
		"at": sent_at_usec,
		"status": ai_status,
		"match": {
			"state": observation.match_state,
			"mode": observation.match_mode,
			"arena": observation.arena_id,
			"tick": observation.physics_tick,
			"turn": observation.expected_balloon_player_id,
			"round": observation.round_number,
			"score": [observation.player_1_score, observation.player_2_score],
			"sets": [observation.player_1_sets, observation.player_2_sets],
			"bounds": [
				snappedf(observation.arena_playable_bounds.position.x, 0.1),
				snappedf(observation.arena_playable_bounds.position.y, 0.1),
				snappedf(observation.arena_playable_bounds.size.x, 0.1),
				snappedf(observation.arena_playable_bounds.size.y, 0.1),
			],
		},
		"players": {
			"p1": _player_array(
				observation.player_1_position,
				observation.player_1_velocity,
				observation.player_1_movement_state,
				observation.player_1_is_on_floor,
				observation.player_1_is_dashing,
				observation.player_1_dash_available
			),
			"p2": _player_array(
				observation.player_2_position,
				observation.player_2_velocity,
				observation.player_2_movement_state,
				observation.player_2_is_on_floor,
				observation.player_2_is_dashing,
				observation.player_2_dash_available
			),
		},
		"balloon": {
			"p": _vector_to_array(observation.balloon_position),
			"v": _vector_to_array(observation.balloon_velocity),
			"serve": observation.balloon_waiting_for_first_touch,
		},
		"policy": {
			"kind": "heuristic",
			"model": "not_applicable",
			"diff": _difficulty_name(active_configuration.difficulty),
			"style": _style_name(active_configuration.play_style),
			"selected": current_action,
			"next": next_intent,
			"next_available": false,
			"decision_tick": (
				decision_observation.physics_tick
				if decision_observation != null and decision != null
				else null
			),
			"candidates": candidates,
			"latency_usec": latency_usec if latency_available else null,
		},
		"prediction": {
			"kind": "estimate",
			"source_tick": (
				decision_observation.physics_tick
				if decision_observation != null and prediction != null
				else null
			),
			"status": _prediction_status(prediction),
			"stop": _short_text(prediction.stop_reason) if prediction != null else "",
			"samples": prediction_samples,
		},
		"rival": estimate,
	}


static func _player_array(
	position: Vector2,
	velocity: Vector2,
	movement_state: String,
	is_on_floor: bool,
	is_dashing: bool,
	dash_available: bool
) -> Array:
	return [
		_vector_to_array(position),
		_vector_to_array(velocity),
		movement_state,
		is_on_floor,
		is_dashing,
		dash_available,
	]


static func _estimate_dictionary(estimate: AIOpponentEstimate) -> Dictionary:
	if estimate == null:
		return {"available": false}
	return {
		"available": true,
		"n": estimate.sample_count,
		"rates": [
			snappedf(estimate.movement_left_rate, 0.01),
			snappedf(estimate.movement_idle_rate, 0.01),
			snappedf(estimate.movement_right_rate, 0.01),
			snappedf(estimate.position_left_rate, 0.01),
			snappedf(estimate.position_center_rate, 0.01),
			snappedf(estimate.position_right_rate, 0.01),
			snappedf(estimate.jump_rate, 0.01),
			snappedf(estimate.dash_rate, 0.01),
			snappedf(estimate.balloon_response_rate, 0.01),
		],
	}


static func _vector_to_array(value: Vector2) -> Array[float]:
	return [snappedf(value.x, 0.1), snappedf(value.y, 0.1)]


static func _short_text(value: String) -> String:
	return value.substr(0, MAX_TEXT_LENGTH)


static func _reason_code(value: String) -> String:
	match value:
		"approach_nearest_predicted_balloon_point":
			return "approach"
		"position_for_in_turn_return":
			return "return"
		"jump_available_for_elevated_intercept":
			return "jump"
		"dash_available_for_distant_intercept":
			return "dash"
		"safe_recovery_position_reached":
			return "safe"
		"return_to_controlled_player_recovery_position":
			return "home"
		"retreat_from_opponent_turn_balloon":
			return "retreat"
		"waiting_for_first_touch":
			return "serve"
		"hold_position":
			return "hold"
		"opponent_has_turn":
			return "other"
		"balloon_contacts_not_armed":
			return "unarmed"
		"trajectory_uncertain":
			return "uncertain"
		"jump_not_needed_for_target":
			return "no_jump"
		"player_not_grounded":
			return "airborne"
		"jump_release_required":
			return "release"
		"dash_unavailable":
			return "no_dash"
		"dash_cooldown":
			return "cooldown"
		"dash_not_needed_for_target":
			return "no_dash"
	return value.substr(0, 8)


static func _difficulty_name(value: AIConfiguration.Difficulty) -> String:
	match value:
		AIConfiguration.Difficulty.EASY:
			return "easy"
		AIConfiguration.Difficulty.NORMAL:
			return "normal"
		AIConfiguration.Difficulty.HARD:
			return "hard"
		AIConfiguration.Difficulty.EXPERT:
			return "expert"
	return "unavailable"


static func _style_name(value: AIConfiguration.PlayStyle) -> String:
	match value:
		AIConfiguration.PlayStyle.DEFENSIVE:
			return "defensive"
		AIConfiguration.PlayStyle.BALANCED:
			return "balanced"
		AIConfiguration.PlayStyle.AGGRESSIVE:
			return "aggressive"
		AIConfiguration.PlayStyle.ADAPTIVE:
			return "adaptive"
	return "unavailable"


static func _prediction_status(value: AITrajectoryPrediction) -> String:
	if value == null:
		return "unavailable"
	match value.status:
		AITrajectoryPrediction.Status.COMPLETE:
			return "complete"
		AITrajectoryPrediction.Status.UNCERTAIN:
			return "uncertain"
		AITrajectoryPrediction.Status.TRUNCATED:
			return "truncated"
		AITrajectoryPrediction.Status.STATIONARY:
			return "stationary"
	return "unavailable"


func _report_error(message: String) -> bool:
	if message != _last_error:
		push_warning(message)
	_last_error = message
	return false
