class_name AIOpponentMemory
extends RefCounted

const MAX_SAMPLES := 64
const MOVEMENT_DEAD_ZONE := 8.0
const RESPONSE_SPEED_THRESHOLD := 20.0

var _samples: Array[Dictionary] = []
var _last_physics_tick: int = -1
var _has_previous_sample: bool = false
var _previous_player_on_floor: bool = false
var _previous_player_is_dashing: bool = false


func reset() -> void:
	_samples.clear()
	_last_physics_tick = -1
	_has_previous_sample = false
	_previous_player_on_floor = false
	_previous_player_is_dashing = false


func observe(observation: AIObservation) -> bool:
	if observation == null:
		push_error("Opponent memory cannot observe a null AI snapshot.")
		return false
	if observation.physics_tick == _last_physics_tick:
		return false
	if (
		observation.match_mode != "human_vs_ai"
		or observation.match_state != "active"
	):
		return false

	var horizontal_velocity := observation.player_1_velocity.x
	var movement := 0
	if horizontal_velocity < -MOVEMENT_DEAD_ZONE:
		movement = -1
	elif horizontal_velocity > MOVEMENT_DEAD_ZONE:
		movement = 1
	var arena_width := maxf(observation.arena_playable_bounds.size.x, 1.0)
	var normalized_position := (
		observation.player_1_position.x
		- observation.arena_playable_bounds.position.x
	) / arena_width
	var position_bucket := 1
	if normalized_position < 0.33:
		position_bucket = 0
	elif normalized_position > 0.67:
		position_bucket = 2
	var balloon_offset := observation.balloon_position - observation.player_1_position
	var responding_to_balloon := (
		observation.player_1_velocity.length() > MOVEMENT_DEAD_ZONE
		and not balloon_offset.is_zero_approx()
		and observation.player_1_velocity.dot(balloon_offset.normalized())
			> RESPONSE_SPEED_THRESHOLD
	)
	var sample := {
		"movement": movement,
		"position": position_bucket,
		"jump": (
			_has_previous_sample
			and _previous_player_on_floor
			and not observation.player_1_is_on_floor
			and observation.player_1_velocity.y < 0.0
		),
		"dash": observation.player_1_is_dashing and not _previous_player_is_dashing,
		"balloon_response": responding_to_balloon,
	}
	_samples.append(sample)
	if _samples.size() > MAX_SAMPLES:
		_samples.pop_front()
	_last_physics_tick = observation.physics_tick
	_has_previous_sample = true
	_previous_player_on_floor = observation.player_1_is_on_floor
	_previous_player_is_dashing = observation.player_1_is_dashing
	return true


func estimate() -> AIOpponentEstimate:
	if _samples.is_empty():
		return AIOpponentEstimate.new(0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	var movement_counts := [0, 0, 0]
	var position_counts := [0, 0, 0]
	var jump_count := 0
	var dash_count := 0
	var response_count := 0
	for sample: Dictionary in _samples:
		movement_counts[int(sample["movement"]) + 1] += 1
		position_counts[int(sample["position"])] += 1
		jump_count += int(sample["jump"])
		dash_count += int(sample["dash"])
		response_count += int(sample["balloon_response"])
	var sample_count := _samples.size()
	var inverse_count := 1.0 / float(sample_count)
	return AIOpponentEstimate.new(
		sample_count,
		movement_counts[0] * inverse_count,
		movement_counts[1] * inverse_count,
		movement_counts[2] * inverse_count,
		position_counts[0] * inverse_count,
		position_counts[1] * inverse_count,
		position_counts[2] * inverse_count,
		jump_count * inverse_count,
		dash_count * inverse_count,
		response_count * inverse_count
	)
