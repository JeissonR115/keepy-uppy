class_name AIBenchmarkMatchObserver
extends RefCounted

const SCHEMA_VERSION := 1
const VALID_PLAYER_IDS := ["player_1", "player_2"]

var _manager: MatchManager
var _seed: int
var _arena_id: String
var _player_1_profile: String
var _player_2_profile: String
var _events: Array[Dictionary] = []
var _opening_server_id: String
var _coin_toss_result: String
var _match_winner_id: String
var _failure_reason: String


func attach(
	manager: MatchManager,
	episode_seed: int,
	arena_id: String,
	player_1_profile: String,
	player_2_profile: String
) -> bool:
	if (
		manager == null
		or episode_seed < 0
		or episode_seed >= AIEpisodeRecord.MAX_SAFE_SEED
		or arena_id.is_empty()
		or not AIBenchmarkProtocol.PROFILE_ORDER.has(player_1_profile)
		or not AIBenchmarkProtocol.PROFILE_ORDER.has(player_2_profile)
		or _manager != null
	):
		push_error("Benchmark match observer received an invalid or repeated configuration.")
		return false
	_manager = manager
	_seed = episode_seed
	_arena_id = arena_id
	_player_1_profile = player_1_profile
	_player_2_profile = player_2_profile
	manager.coin_toss_completed.connect(_on_coin_toss_completed)
	manager.round_ended.connect(_on_round_ended)
	manager.downward_fault_replayed.connect(_on_downward_fault_replayed)
	manager.set_won.connect(_on_set_won)
	manager.match_ended.connect(_on_match_ended)
	return true


func detach() -> void:
	if _manager == null or not is_instance_valid(_manager):
		_manager = null
		return
	_disconnect_if_connected(_manager.coin_toss_completed, _on_coin_toss_completed)
	_disconnect_if_connected(_manager.round_ended, _on_round_ended)
	_disconnect_if_connected(_manager.downward_fault_replayed, _on_downward_fault_replayed)
	_disconnect_if_connected(_manager.set_won, _on_set_won)
	_disconnect_if_connected(_manager.match_ended, _on_match_ended)
	_manager = null


func make_complete_summary(
	record: AIEpisodeRecord,
	target_score: int,
	sets_to_win: int,
	split: String
) -> Dictionary:
	if (
		_manager == null
		or record == null
		or not _failure_reason.is_empty()
		or _manager.match_state != MatchManager.MatchState.COMPLETE
		or not AIBenchmarkProtocol.is_seed_allowed(_seed, split)
	):
		return _reject("Benchmark match did not finish in a valid configured state.")
	var record_data := record.to_dictionary()
	if not AIEpisodeRecord.validate_dictionary(record_data):
		return _reject("Benchmark episode record failed schema validation.")
	var terminal: Dictionary = record_data["terminal_outcome"]
	var initial: Dictionary = record_data["initial_observation"]
	if (
		record_data["seed"] != _seed
		or record_data["opponent_seed"] != _seed
		or record_data["arena_id"] != _arena_id
		or record_data["profile"] != _player_1_profile
		or record_data["opponent_profile"] != _player_2_profile
		or record_data["controlled_player_id"] != PlayerActionCatalog.PLAYER_ONE_PREFIX
		or initial["match_mode"] != "offline_episode"
		or initial["round_server_id"] != _opening_server_id
		or initial["target_score"] != target_score
		or initial["sets_to_win"] != sets_to_win
		or _opening_server_id.is_empty()
		or _match_winner_id.is_empty()
		or terminal["winner_id"] != _match_winner_id
		or _player_id(_manager.match_winner) != _match_winner_id
		or terminal["player_1_sets"] != _manager.player_1_sets
		or terminal["player_2_sets"] != _manager.player_2_sets
		or _events.size() > AIBenchmarkProtocol.MAX_EVENTS_PER_MATCH
		or _count_events("point_awarded") == 0
		or _count_events("set_won") != _manager.player_1_sets + _manager.player_2_sets
	):
		return _reject("Benchmark episode, initial conditions, or authoritative events disagree.")

	var summary := {
		"schema_version": SCHEMA_VERSION,
		"status": "complete",
		"split": split,
		"seed": _seed,
		"arena_id": _arena_id,
		"player_1_profile": _player_1_profile,
		"player_2_profile": _player_2_profile,
		"player_1_id": PlayerActionCatalog.PLAYER_ONE_PREFIX,
		"player_2_id": PlayerActionCatalog.PLAYER_TWO_PREFIX,
		"target_score": target_score,
		"sets_to_win": sets_to_win,
		"smoke_only": (
			target_score != AIBenchmarkProtocol.DEFAULT_TARGET_SCORE
			or sets_to_win != AIBenchmarkProtocol.DEFAULT_SETS_TO_WIN
		),
		"record_schema_version": AIEpisodeRecord.SCHEMA_VERSION,
		"observation_schema_version": AIObservation.SCHEMA_VERSION,
		"policy_seed_mode": "shared_match_seed",
		"initial_observation": initial.duplicate(true),
		"coin_toss_result": _coin_toss_result,
		"opening_server_id": _opening_server_id,
		"match_winner_id": _match_winner_id,
		"terminal_outcome": terminal.duplicate(true),
		"duration_ticks": record_data["duration_ticks"],
		"decision_count": record_data["decisions"].size(),
		"action_counts_by_player": _action_counts(record_data["decisions"]),
		"events": _events.duplicate(true),
	}
	if not validate_summary(summary):
		return _reject("Benchmark match summary failed its integrity checks.")
	return summary


func _on_coin_toss_completed(result: String, first_server: CharacterBody2D) -> void:
	if not _opening_server_id.is_empty():
		_failure_reason = "duplicate_coin_toss_event"
		return
	_opening_server_id = _player_id(first_server)
	_coin_toss_result = result
	if (
		not VALID_PLAYER_IDS.has(_opening_server_id)
		or not ["HEADS", "TAILS"].has(_coin_toss_result)
	):
		_failure_reason = "invalid_coin_toss_event"


func _on_round_ended(
	point_winner: CharacterBody2D,
	player_1_score: int,
	player_2_score: int
) -> void:
	_record_event({
		"type": "point_awarded",
		"physics_tick": Engine.get_physics_frames(),
		"round_number": _manager.round_number,
		"point_winner_id": _player_id(point_winner),
		"player_1_score": player_1_score,
		"player_2_score": player_2_score,
		"round_end_reason": _manager.round_end_reason,
		"faulting_player_id": _player_id(_manager.round_faulting_player),
	})


func _on_downward_fault_replayed(
	player: CharacterBody2D,
	point_deducted: bool
) -> void:
	_record_event({
		"type": "downward_fault",
		"physics_tick": Engine.get_physics_frames(),
		"round_number": _manager.round_number,
		"faulting_player_id": _player_id(player),
		"point_deducted": point_deducted,
		"player_1_score": _manager.player_1_score,
		"player_2_score": _manager.player_2_score,
	})


func _on_set_won(
	set_winner: CharacterBody2D,
	player_1_set_score: int,
	player_2_set_score: int,
	player_1_sets: int,
	player_2_sets: int
) -> void:
	_record_event({
		"type": "set_won",
		"physics_tick": Engine.get_physics_frames(),
		"round_number": _manager.round_number,
		"set_winner_id": _player_id(set_winner),
		"player_1_set_score": player_1_set_score,
		"player_2_set_score": player_2_set_score,
		"player_1_sets": player_1_sets,
		"player_2_sets": player_2_sets,
	})


func _on_match_ended(winner: CharacterBody2D) -> void:
	_match_winner_id = _player_id(winner)
	if not VALID_PLAYER_IDS.has(_match_winner_id):
		_failure_reason = "invalid_match_winner"


func _record_event(event: Dictionary) -> void:
	if _events.size() >= AIBenchmarkProtocol.MAX_EVENTS_PER_MATCH:
		_failure_reason = "event_limit"
		return
	_events.append(event)


func _action_counts(decisions: Array) -> Dictionary:
	var counts := {
		PlayerActionCatalog.PLAYER_ONE_PREFIX: _empty_action_counts(),
		PlayerActionCatalog.PLAYER_TWO_PREFIX: _empty_action_counts(),
	}
	for decision: Dictionary in decisions:
		var observation: Dictionary = decision["observation"]
		var player_id: String = observation["controlled_player_id"]
		var action: Dictionary = decision["action"]
		var command: Dictionary = action["command"]
		var player_counts: Dictionary = counts[player_id]
		var intents: Dictionary = player_counts["intents"]
		var intent: String = action["intent"]
		intents[intent] = int(intents.get(intent, 0)) + 1
		var pressed: Array = command["just_pressed_actions"]
		if pressed.has(PlayerActionCatalog.ACTION_JUMP):
			player_counts["jump_press_commands"] += 1
		if pressed.has(PlayerActionCatalog.ACTION_DASH):
			player_counts["dash_press_commands"] += 1
		var held: Array = command["held_actions"]
		if held.has(PlayerActionCatalog.ACTION_JUMP):
			player_counts["jump_hold_commands"] += 1
	return counts


func _empty_action_counts() -> Dictionary:
	return {
		"intents": {},
		"jump_press_commands": 0,
		"jump_hold_commands": 0,
		"dash_press_commands": 0,
	}


func _count_events(event_type: String) -> int:
	var count := 0
	for event: Dictionary in _events:
		if event.get("type") == event_type:
			count += 1
	return count


func _player_id(player: CharacterBody2D) -> String:
	if player == _manager.player_1:
		return PlayerActionCatalog.PLAYER_ONE_PREFIX
	if player == _manager.player_2:
		return PlayerActionCatalog.PLAYER_TWO_PREFIX
	return ""


func _reject(reason: String) -> Dictionary:
	push_error(reason)
	return {}


func _disconnect_if_connected(signal_ref: Signal, callable: Callable) -> void:
	if signal_ref.is_connected(callable):
		signal_ref.disconnect(callable)


static func validate_summary(summary: Dictionary) -> bool:
	if (
		summary.size() != 24
		or int(summary.get("schema_version", -1)) != SCHEMA_VERSION
		or summary.get("status") != "complete"
		or not AIBenchmarkProtocol.is_seed_allowed(
			int(summary.get("seed", -1)),
			String(summary.get("split", ""))
		)
		or not AIBenchmarkProtocol.PROFILE_ORDER.has(summary.get("player_1_profile"))
		or not AIBenchmarkProtocol.PROFILE_ORDER.has(summary.get("player_2_profile"))
		or typeof(summary.get("initial_observation")) != TYPE_DICTIONARY
		or typeof(summary.get("terminal_outcome")) != TYPE_DICTIONARY
		or typeof(summary.get("events")) != TYPE_ARRAY
		or summary["events"].size() > AIBenchmarkProtocol.MAX_EVENTS_PER_MATCH
		or typeof(summary.get("action_counts_by_player")) != TYPE_DICTIONARY
		or not VALID_PLAYER_IDS.has(summary.get("opening_server_id"))
		or not VALID_PLAYER_IDS.has(summary.get("match_winner_id"))
		or summary.get("match_winner_id") != summary["terminal_outcome"].get("winner_id")
		or not ["HEADS", "TAILS"].has(summary.get("coin_toss_result"))
		or not _non_negative_integer(summary.get("duration_ticks"))
		or int(summary.get("duration_ticks")) == 0
		or not _non_negative_integer(summary.get("decision_count"))
		or int(summary.get("decision_count")) == 0
		or int(summary.get("record_schema_version", -1)) != AIEpisodeRecord.SCHEMA_VERSION
		or int(summary.get("observation_schema_version", -1)) != AIObservation.SCHEMA_VERSION
		or summary.get("policy_seed_mode") != "shared_match_seed"
	):
		return false
	if (
		not AIEpisodeRecord._validate_observation(
			summary["initial_observation"],
			String(summary.get("arena_id", ""))
		)
		or summary["initial_observation"].get("controlled_player_id")
			!= PlayerActionCatalog.PLAYER_ONE_PREFIX
		or summary["initial_observation"].get("match_mode") != "offline_episode"
		or summary["initial_observation"].get("match_state") != "active"
		or summary["initial_observation"].get("arena_id") != summary.get("arena_id")
		or summary["initial_observation"].get("round_server_id")
			!= summary.get("opening_server_id")
		or summary["initial_observation"].get("target_score")
			!= summary.get("target_score")
		or summary["initial_observation"].get("sets_to_win")
			!= summary.get("sets_to_win")
		or summary["terminal_outcome"].get("winner_id")
			!= summary.get("match_winner_id")
	):
		return false
	for event: Variant in summary["events"]:
		if typeof(event) != TYPE_DICTIONARY or not _valid_event(event):
			return false
	return true


static func _valid_event(event: Dictionary) -> bool:
	var event_type: String = event.get("type", "")
	if not _non_negative_integer(event.get("physics_tick")):
		return false
	match event_type:
		"point_awarded":
			return (
				VALID_PLAYER_IDS.has(event.get("point_winner_id"))
				and _non_negative_integer(event.get("player_1_score"))
				and _non_negative_integer(event.get("player_2_score"))
				and typeof(event.get("round_end_reason")) == TYPE_STRING
				and not String(event.get("round_end_reason")).is_empty()
				and (
					event.get("faulting_player_id") == ""
					or VALID_PLAYER_IDS.has(event.get("faulting_player_id"))
				)
			)
		"downward_fault":
			return (
				VALID_PLAYER_IDS.has(event.get("faulting_player_id"))
				and typeof(event.get("point_deducted")) == TYPE_BOOL
				and _non_negative_integer(event.get("player_1_score"))
				and _non_negative_integer(event.get("player_2_score"))
			)
		"set_won":
			return (
				VALID_PLAYER_IDS.has(event.get("set_winner_id"))
				and _non_negative_integer(event.get("player_1_set_score"))
				and _non_negative_integer(event.get("player_2_set_score"))
				and _non_negative_integer(event.get("player_1_sets"))
				and _non_negative_integer(event.get("player_2_sets"))
			)
	return false


static func _non_negative_integer(value: Variant) -> bool:
	return (
		typeof(value) == TYPE_INT
		or (typeof(value) == TYPE_FLOAT and is_finite(value) and floorf(value) == value)
	) and int(value) >= 0
