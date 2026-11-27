class_name AIEpisodeRecord
extends RefCounted

const SCHEMA_VERSION := 2
const MAX_SAFE_SEED := 9007199254740991
const MAX_DECISIONS := 1024
const MAX_DECISIONS_PER_PLAYER := 512
const RECORDED_PROFILES := [
	"defensive",
	"aggressive",
	"balanced",
	"variable",
	"utility_baseline",
]
const MAX_EXPORT_FILE_BYTES := 4 * 1024 * 1024
const MAX_EXPORT_FILES := 16
const MAX_EXPORT_TOTAL_BYTES := 64 * 1024 * 1024

var schema_version: int:
	get:
		return SCHEMA_VERSION
var seed: int:
	get:
		return _seed
var opponent_seed: int:
	get:
		return _opponent_seed
var arena_id: String:
	get:
		return _arena_id
var difficulty: String:
	get:
		return _difficulty
var play_style: String:
	get:
		return _play_style
var profile: String:
	get:
		return _profile
var opponent_profile: String:
	get:
		return _opponent_profile
var controlled_player_id: String:
	get:
		return _controlled_player_id
var initial_observation: Dictionary:
	get:
		return _initial_observation.duplicate(true)
var decisions: Array[Dictionary]:
	get:
		return _decisions.duplicate(true)
var terminal_outcome: Dictionary:
	get:
		return _terminal_outcome.duplicate(true)
var truncated: bool:
	get:
		return _truncated
var duration_ticks: int:
	get:
		return _duration_ticks
var finish_reason: String:
	get:
		return _finish_reason
var status: String:
	get:
		return _status
var is_complete: bool:
	get:
		return _status == "complete"

var _seed: int
var _opponent_seed: int
var _arena_id: String
var _difficulty: String
var _play_style: String
var _profile: String
var _opponent_profile: String
var _controlled_player_id: String
var _initial_observation: Dictionary
var _decisions: Array[Dictionary] = []
var _terminal_outcome: Dictionary = {}
var _truncated: bool = false
var _truncation_reported: bool = false
var _duration_ticks: int = 0
var _finish_reason: String
var _status: String = "not_started"
var _start_physics_tick: int = -1
var _last_decision_ticks: Dictionary = {}
var _decision_counts: Dictionary = {}


func capture_start(
	episode_seed: int,
	observation: AIObservation,
	configuration: AIConfiguration,
	episode_profile: String = "utility_baseline",
	other_profile: String = "utility_baseline",
	other_seed: int = -1
) -> bool:
	if observation == null or configuration == null:
		push_error("Episode record requires an observation and AI configuration.")
		return false
	if episode_seed < 0 or episode_seed > MAX_SAFE_SEED:
		push_error("Episode record seed is outside its supported exact-integer range.")
		return false
	if other_seed < -1 or other_seed > MAX_SAFE_SEED:
		push_error("Episode record opponent seed is outside its supported range.")
		return false
	var expected_match_mode := _match_mode_for_profile(episode_profile)
	if observation.match_mode != expected_match_mode or observation.match_state != "active":
		push_error("Episode record requires the active match mode for its policy type.")
		return false
	if not RECORDED_PROFILES.has(episode_profile) or not RECORDED_PROFILES.has(other_profile):
		push_error("Episode record contains an unsupported reference profile.")
		return false
	if not _initial_observation.is_empty():
		push_error("Episode record initial state can only be captured once.")
		return false
	_seed = episode_seed
	_opponent_seed = other_seed if other_seed >= 0 else episode_seed
	_arena_id = observation.arena_id
	_difficulty = _difficulty_name(configuration.difficulty)
	_play_style = _play_style_name(configuration.play_style)
	_profile = episode_profile
	_opponent_profile = other_profile
	_controlled_player_id = observation.controlled_player_id
	_initial_observation = observation.to_dictionary()
	_start_physics_tick = observation.physics_tick
	_status = "recording"
	return true


func append_decision(
	observation: AIObservation,
	action: AIAction,
	command: PlayerInputCommand,
	active_profile: String = "utility_baseline"
) -> bool:
	if _status != "recording":
		push_error("Episode decisions can only be appended while the episode is recording.")
		return false
	if (
		observation == null
		or action == null
		or command == null
		or observation.match_mode != _match_mode_for_profile(_profile)
		or observation.match_state != "active"
		or observation.arena_id != _arena_id
		or not RECORDED_PROFILES.has(active_profile)
	):
		push_error("Episode decision does not match the active recorded episode.")
		return false
	var player_id := observation.controlled_player_id
	if not [
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.PLAYER_TWO_PREFIX,
	].has(player_id):
		push_error("Episode decision observation has no supported controlled player.")
		return false
	if observation.physics_tick <= int(_last_decision_ticks.get(player_id, -1)):
		push_error("Each player's episode decisions must use newer physics-tick observations.")
		return false
	if (
		_decisions.size() >= MAX_DECISIONS
		or int(_decision_counts.get(player_id, 0)) >= MAX_DECISIONS_PER_PLAYER
	):
		_truncated = true
		mark_incomplete("decision_limit")
		if not _truncation_reported:
			push_error("Episode decision limit reached; remaining decisions are not recorded.")
			_truncation_reported = true
		return false
	_decisions.append({
		"observation": observation.to_dictionary(),
		"action": {
			"intent": action.intent_id,
			"score": action.score,
			"reason": action.reason,
			"profile": active_profile,
			"command": command.to_dictionary(),
		},
	})
	_last_decision_ticks[player_id] = observation.physics_tick
	_decision_counts[player_id] = int(_decision_counts.get(player_id, 0)) + 1
	return true


func complete_from(manager: MatchManager) -> bool:
	if is_complete:
		push_error("Episode record already contains an authoritative terminal result.")
		return false
	if _status != "recording":
		push_error("Only a recording episode can be completed.")
		return false
	if _initial_observation.is_empty():
		push_error("Episode record cannot complete before its initial observation is captured.")
		return false
	if _decisions.is_empty():
		mark_incomplete("no_decisions")
		push_error("Episode record cannot complete without recorded observations and commands.")
		return false
	if _truncated:
		mark_incomplete("decision_limit")
		push_error("Truncated episode cannot be classified as a complete match.")
		return false
	if manager == null or manager.match_state != MatchManager.MatchState.COMPLETE:
		push_error("Episode record can only complete from an authoritative match result.")
		return false
	if manager.match_winner == null:
		push_error("Completed episode has no authoritative match winner.")
		return false
	var winner_id := _player_id(manager, manager.match_winner)
	if winner_id.is_empty():
		push_error("Episode winner is not a recognized match player.")
		return false
	_terminal_outcome = {
		"winner_id": winner_id,
		"player_1_sets": manager.player_1_sets,
		"player_2_sets": manager.player_2_sets,
		"round_end_reason": manager.round_end_reason,
	}
	_duration_ticks = maxi(Engine.get_physics_frames() - _start_physics_tick, 0)
	_finish_reason = "match_complete"
	_status = "complete"
	return true


func mark_incomplete(reason: String) -> void:
	if _status == "complete" or _status == "discarded":
		push_error("A completed or discarded episode cannot be marked incomplete.")
		return
	_status = "incomplete"
	_finish_reason = _bounded_reason(reason)


func mark_discarded(reason: String) -> void:
	if _status == "complete":
		push_error("A completed episode cannot be discarded.")
		return
	_status = "discarded"
	_finish_reason = _bounded_reason(reason)


func to_dictionary() -> Dictionary:
	return {
		"schema_version": schema_version,
		"seed": seed,
		"opponent_seed": opponent_seed,
		"arena_id": arena_id,
		"difficulty": difficulty,
		"play_style": play_style,
		"profile": profile,
		"opponent_profile": opponent_profile,
		"controlled_player_id": controlled_player_id,
		"initial_observation": initial_observation,
		"decisions": decisions,
		"terminal_outcome": terminal_outcome,
		"duration_ticks": duration_ticks,
		"finish_reason": finish_reason,
		"status": status,
		"truncated": truncated,
	}


static func validate_dictionary(record: Dictionary) -> bool:
	if not _has_keys(
		record,
		[
			"schema_version",
			"seed",
			"opponent_seed",
			"arena_id",
			"difficulty",
			"play_style",
			"profile",
			"opponent_profile",
			"controlled_player_id",
			"initial_observation",
			"decisions",
			"terminal_outcome",
			"duration_ticks",
			"finish_reason",
			"status",
			"truncated",
		]
	) or record.size() != 16:
		push_error("Episode record has missing or unsupported fields.")
		return false
	if (
		not _is_integer_number(record["schema_version"])
		or int(record["schema_version"]) != SCHEMA_VERSION
	):
		push_error("Episode record schema version is unsupported.")
		return false
	if (
		not _is_integer_number(record["seed"])
		or int(record["seed"]) < 0
		or int(record["seed"]) > MAX_SAFE_SEED
	):
		push_error("Episode record seed is outside its supported range.")
		return false
	if (
		not _is_integer_number(record["opponent_seed"])
		or int(record["opponent_seed"]) < 0
		or int(record["opponent_seed"]) > MAX_SAFE_SEED
	):
		push_error("Episode record opponent seed is outside its supported range.")
		return false
	if (
		typeof(record["arena_id"]) != TYPE_STRING
		or String(record["arena_id"]).is_empty()
		or String(record["arena_id"]).length() > 64
	):
		push_error("Episode record arena ID is invalid.")
		return false
	if not ["easy", "normal", "hard", "expert"].has(record["difficulty"]):
		push_error("Episode record difficulty is unsupported.")
		return false
	if not ["defensive", "balanced", "aggressive", "adaptive"].has(record["play_style"]):
		push_error("Episode record play style is unsupported.")
		return false
	if (
		not RECORDED_PROFILES.has(record["profile"])
		or not RECORDED_PROFILES.has(record["opponent_profile"])
		or not [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		].has(record["controlled_player_id"])
	):
		push_error("Episode record profile or controlled player is unsupported.")
		return false
	var expected_match_mode := _match_mode_for_profile(String(record["profile"]))
	if (
		(record["profile"] == "utility_baseline"
			and record["opponent_profile"] != "utility_baseline")
		or (record["profile"] != "utility_baseline"
			and not [
				"defensive",
				"aggressive",
				"balanced",
				"variable",
			].has(record["opponent_profile"]))
	):
		push_error("Episode policy profiles do not match the record type.")
		return false
	if typeof(record["initial_observation"]) != TYPE_DICTIONARY:
		push_error("Episode record initial observation must be a dictionary.")
		return false
	if (
		not _validate_observation(record["initial_observation"], String(record["arena_id"]))
		or record["initial_observation"]["controlled_player_id"]
			!= record["controlled_player_id"]
		or record["initial_observation"]["match_mode"] != expected_match_mode
	):
		return false
	if typeof(record["decisions"]) != TYPE_ARRAY or record["decisions"].size() > MAX_DECISIONS:
		push_error("Episode record decision history exceeds its supported bound.")
		return false
	var last_ticks: Dictionary = {}
	var decision_counts: Dictionary = {}
	last_ticks[record["controlled_player_id"]] = int(
		record["initial_observation"]["physics_tick"]
	)
	for decision: Variant in record["decisions"]:
		if typeof(decision) != TYPE_DICTIONARY or not _has_keys(
			decision,
			["observation", "action"]
		) or decision.size() != 2:
			push_error("Episode record contains a malformed decision.")
			return false
		var observation: Variant = decision["observation"]
		if (
			typeof(observation) != TYPE_DICTIONARY
			or not _validate_observation(observation, String(record["arena_id"]))
			or observation["match_mode"] != expected_match_mode
		):
			return false
		var tick := int(observation["physics_tick"])
		var player_id: String = observation["controlled_player_id"]
		if tick <= int(last_ticks.get(player_id, -1)):
			push_error("Each player's episode decision ticks must be strictly increasing.")
			return false
		last_ticks[player_id] = tick
		decision_counts[player_id] = int(decision_counts.get(player_id, 0)) + 1
		if int(decision_counts[player_id]) > MAX_DECISIONS_PER_PLAYER:
			push_error("Episode contains too many decisions for one player.")
			return false
		var action: Variant = decision["action"]
		if (
			typeof(action) != TYPE_DICTIONARY
			or not _has_keys(action, ["intent", "score", "reason", "profile", "command"])
			or action.size() != 5
		):
			push_error("Episode record contains a malformed selected action.")
			return false
		if (
			not [
				"wait",
				"recover",
				"intercept",
				"return",
				"jump_intercept",
				"dash_intercept",
			].has(action["intent"])
			or not _is_finite_number(action["score"])
			or float(action["score"]) < 0.0
			or typeof(action["reason"]) != TYPE_STRING
			or String(action["reason"]).length() > 128
			or not RECORDED_PROFILES.has(action["profile"])
			or typeof(action["command"]) != TYPE_DICTIONARY
			or not _validate_command(action["command"])
			or not _active_profile_matches(
				String(record["profile"])
				if player_id == record["controlled_player_id"]
				else String(record["opponent_profile"]),
				String(action["profile"])
			)
		):
			push_error("Episode record selected action is invalid or out of range.")
			return false
		if (
			[
				"intercept",
				"return",
				"jump_intercept",
				"dash_intercept",
			].has(action["intent"])
			and (
				observation["expected_balloon_player_id"] != player_id
				or not observation["balloon_player_contacts_armed"]
				or not observation["accepting_gameplay_input"]
			)
		):
			push_error("Episode record contains an out-of-turn or unavailable contact action.")
			return false
	if typeof(record["terminal_outcome"]) != TYPE_DICTIONARY:
		push_error("Episode terminal outcome must be a dictionary.")
		return false
	if not _validate_terminal_outcome(record["terminal_outcome"]):
		return false
	if (
		not _is_integer_number(record["duration_ticks"])
		or int(record["duration_ticks"]) < 0
		or typeof(record["finish_reason"]) != TYPE_STRING
		or record["finish_reason"] != "match_complete"
		or record["status"] != "complete"
		or typeof(record["truncated"]) != TYPE_BOOL
		or bool(record["truncated"])
		or record["decisions"].is_empty()
	):
		push_error("Episode record is incomplete, truncated, or has no valid completion.")
		return false
	if (
		record["profile"] != "utility_baseline"
		and (
			int(decision_counts.get(PlayerActionCatalog.PLAYER_ONE_PREFIX, 0)) == 0
			or int(decision_counts.get(PlayerActionCatalog.PLAYER_TWO_PREFIX, 0)) == 0
		)
	):
		push_error("Reference episode record must contain decisions from both players.")
		return false
	return true


func append_to_local_file(file_name: String = "episodes.jsonl") -> bool:
	if not is_complete:
		push_error("Only completed episode records can be exported.")
		return false
	var record := to_dictionary()
	if not validate_dictionary(record):
		return false
	if (
		not file_name.is_valid_filename()
		or not file_name.ends_with(".jsonl")
		or file_name.length() > 80
	):
		push_error("Episode export filename must be a safe .jsonl filename.")
		return false
	var payload := JSON.stringify(record)
	var payload_bytes := payload.to_utf8_buffer().size() + 1
	if payload_bytes > MAX_EXPORT_FILE_BYTES:
		push_error("Episode record exceeds the maximum local export size.")
		return false
	var directory := ProjectSettings.globalize_path("user://ai_episodes")
	var directory_error := DirAccess.make_dir_recursive_absolute(directory)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("Could not create the local AI episode directory.")
		return false
	var directory_access := DirAccess.open(directory)
	if directory_access == null:
		push_error("Could not inspect the local AI episode directory.")
		return false
	var episode_file_count := 0
	var total_export_bytes := 0
	for existing_name: String in directory_access.get_files():
		if not existing_name.ends_with(".jsonl"):
			continue
		episode_file_count += 1
		var existing_path := "user://ai_episodes/%s" % existing_name
		var existing_export := FileAccess.open(existing_path, FileAccess.READ)
		if existing_export == null:
			push_error("Could not inspect an existing local AI episode export.")
			return false
		total_export_bytes += existing_export.get_length()
		existing_export.close()
	var path := "user://ai_episodes/%s" % file_name
	var file_already_exists := FileAccess.file_exists(path)
	if not file_already_exists and episode_file_count >= MAX_EXPORT_FILES:
		push_error("Local AI episode export reached its configured file-count bound.")
		return false
	if total_export_bytes + payload_bytes > MAX_EXPORT_TOTAL_BYTES:
		push_error("Local AI episode export reached its configured total-size bound.")
		return false
	var existing_bytes := 0
	if file_already_exists:
		var existing_file := FileAccess.open(path, FileAccess.READ)
		if existing_file == null:
			push_error("Could not inspect the local AI episode file.")
			return false
		existing_bytes = existing_file.get_length()
		if existing_bytes + payload_bytes > MAX_EXPORT_FILE_BYTES:
			existing_file.close()
			push_error("Local AI episode export reached its configured size bound.")
			return false
		var existing_payload := existing_file.get_as_text()
		existing_file.close()
		if not _validate_jsonl(existing_payload):
			push_error("Existing local AI episode export is corrupt or incompatible.")
			return false
	else:
		var created_file := FileAccess.open(path, FileAccess.WRITE)
		if created_file == null:
			push_error("Could not create the local AI episode file.")
			return false
		created_file.close()
	if existing_bytes + payload_bytes > MAX_EXPORT_FILE_BYTES:
		push_error("Local AI episode export reached its configured size bound.")
		return false
	var output_file := FileAccess.open(path, FileAccess.READ_WRITE)
	if output_file == null:
		push_error("Could not open the local AI episode file for writing.")
		return false
	output_file.seek_end()
	output_file.store_line(payload)
	output_file.flush()
	if output_file.get_error() != OK:
		output_file.close()
		push_error("Writing the local AI episode record failed.")
		return false
	output_file.close()
	return true


static func _validate_observation(observation: Dictionary, expected_arena_id: String) -> bool:
	if (
		observation.size() != AIObservation.SERIALIZED_FIELDS.size()
		or not _is_integer_number(observation.get("schema_version"))
		or int(observation["schema_version"]) != AIObservation.SCHEMA_VERSION
		or not _is_integer_number(observation.get("physics_tick"))
		or int(observation["physics_tick"]) < 0
		or not [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		].has(observation.get("controlled_player_id"))
		or not ["human_vs_ai", "offline_episode"].has(observation.get("match_mode"))
		or observation.get("match_state") != "active"
		or observation.get("arena_id") != expected_arena_id
	):
		push_error("Episode observation has an unsupported schema or match context.")
		return false
	for field: Variant in observation:
		if (
			typeof(field) != TYPE_STRING
			or not AIObservation.SERIALIZED_FIELDS.has(String(field))
		):
			push_error("Episode observation contains an unsupported field.")
			return false
		var field_value: Variant = observation[field]
		if typeof(field_value) == TYPE_ARRAY:
			if (
				field_value.size() != 2
				and field_value.size() != 4
			) or not _validate_number_array(field_value, field_value.size()):
				push_error("Episode observation contains a malformed numeric array.")
				return false
		elif (
			typeof(field_value) != TYPE_BOOL
			and typeof(field_value) != TYPE_STRING
			and not _is_finite_number(field_value)
		):
			push_error("Episode observation contains a non-primitive field.")
			return false
	for player_key: String in ["player_1", "player_2"]:
		if (
			not [
				"normal",
				"dash",
				"climb",
			].has(observation.get("%s_movement_state" % player_key))
			or typeof(observation.get("%s_is_on_floor" % player_key)) != TYPE_BOOL
			or typeof(observation.get("%s_is_dashing" % player_key)) != TYPE_BOOL
			or typeof(observation.get("%s_dash_available" % player_key)) != TYPE_BOOL
			or typeof(observation.get("%s_jump_input_blocked_until_release" % player_key))
				!= TYPE_BOOL
		):
			push_error("Episode observation contains invalid player state.")
			return false
	for boolean_key: String in [
		"balloon_sleeping",
		"balloon_waiting_for_first_touch",
		"balloon_player_contacts_armed",
		"accepting_gameplay_input",
		"round_has_valid_contact",
	]:
		if typeof(observation.get(boolean_key)) != TYPE_BOOL:
			push_error("Episode observation contains an invalid boolean field.")
			return false
	for player_id_key: String in [
		"expected_balloon_player_id",
		"round_server_id",
		"next_server_id",
		"last_valid_toucher_id",
		"priority_player_id",
	]:
		if not [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
			AIObservation.NO_PLAYER_ID,
		].has(observation.get(player_id_key)):
			push_error("Episode observation contains an invalid stable player ID.")
			return false
	for vector_key: String in [
		"player_1_position",
		"player_1_velocity",
		"player_1_facing_direction",
		"player_1_dash_direction",
		"player_2_position",
		"player_2_velocity",
		"player_2_facing_direction",
		"player_2_dash_direction",
		"balloon_position",
		"balloon_velocity",
		"arena_safe_margin",
		"arena_player_1_spawn",
		"arena_player_2_spawn",
	]:
		if not _validate_number_array(observation.get(vector_key), 2):
			push_error("Episode observation contains an invalid vector.")
			return false
	if not _validate_number_array(observation.get("arena_playable_bounds"), 4):
		push_error("Episode observation contains invalid arena bounds.")
		return false
	for numeric_key: String in [
		"player_1_dash_cooldown_timer",
		"player_1_climb_stamina",
		"player_1_arena_speed_multiplier",
		"player_2_dash_cooldown_timer",
		"player_2_climb_stamina",
		"player_2_arena_speed_multiplier",
		"balloon_angular_velocity",
		"balloon_gravity_scale",
		"balloon_gravity_strength",
		"balloon_air_resistance",
		"balloon_horizontal_damping",
		"balloon_max_horizontal_speed",
		"balloon_max_fall_speed",
		"balloon_max_hit_speed",
		"balloon_collision_radius",
		"balloon_trampoline_rebound_speed",
		"arena_player_speed_multiplier",
		"arena_balloon_gravity_scale_multiplier",
		"arena_balloon_speed_multiplier",
	]:
		if not _is_finite_number(observation.get(numeric_key)):
			push_error("Episode observation contains a non-finite numeric field.")
			return false
	for integer_key: String in [
		"balloon_collision_mask",
		"player_1_score",
		"player_2_score",
		"player_1_sets",
		"player_2_sets",
		"round_number",
		"target_score",
		"sets_to_win",
	]:
		if not _is_integer_number(observation.get(integer_key)):
			push_error("Episode observation contains an invalid integer field.")
			return false
	if (
		int(observation["round_number"]) < 1
		or int(observation["player_1_score"]) < 0
		or int(observation["player_2_score"]) < 0
		or int(observation["player_1_score"]) > 99
		or int(observation["player_2_score"]) > 99
		or int(observation["player_1_sets"]) < 0
		or int(observation["player_2_sets"]) < 0
		or int(observation["player_1_sets"]) > 99
		or int(observation["player_2_sets"]) > 99
		or int(observation["target_score"]) < 1
		or int(observation["target_score"]) > 99
		or int(observation["sets_to_win"]) < 1
		or int(observation["sets_to_win"]) > 99
		or int(observation["balloon_collision_mask"]) < 0
	):
		push_error("Episode observation contains an out-of-range match setting.")
		return false
	return true


static func _validate_command(command: Dictionary) -> bool:
	if (
		not _has_keys(
			command,
			["horizontal", "vertical", "held_actions", "just_pressed_actions", "just_released_actions"]
		)
		or command.size() != 5
		or not _is_finite_number(command["horizontal"])
		or not _is_finite_number(command["vertical"])
		or absf(float(command["horizontal"])) > 1.0
		or absf(float(command["vertical"])) > 1.0
	):
		return false
	for action_key: String in ["held_actions", "just_pressed_actions", "just_released_actions"]:
		var actions: Variant = command[action_key]
		if typeof(actions) != TYPE_ARRAY or actions.size() > 7:
			return false
		for action: Variant in actions:
			if not [
				PlayerActionCatalog.ACTION_LEFT,
				PlayerActionCatalog.ACTION_RIGHT,
				PlayerActionCatalog.ACTION_UP,
				PlayerActionCatalog.ACTION_DOWN,
				PlayerActionCatalog.ACTION_JUMP,
				PlayerActionCatalog.ACTION_DASH,
				PlayerActionCatalog.ACTION_GRAB,
			].has(action):
				return false
	return true


static func _validate_terminal_outcome(outcome: Dictionary) -> bool:
	if outcome.is_empty():
		push_error("Episode record is missing its authoritative terminal outcome.")
		return false
	if (
		not _has_keys(outcome, ["winner_id", "player_1_sets", "player_2_sets", "round_end_reason"])
		or outcome.size() != 4
		or not [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		].has(outcome["winner_id"])
		or not _is_integer_number(outcome["player_1_sets"])
		or not _is_integer_number(outcome["player_2_sets"])
		or int(outcome["player_1_sets"]) < 0
		or int(outcome["player_2_sets"]) < 0
		or int(outcome["player_1_sets"]) > 99
		or int(outcome["player_2_sets"]) > 99
		or typeof(outcome["round_end_reason"]) != TYPE_STRING
		or String(outcome["round_end_reason"]).length() > 64
	):
		push_error("Episode terminal outcome is malformed or out of range.")
		return false
	return true


static func _validate_number_array(value: Variant, expected_size: int) -> bool:
	if typeof(value) != TYPE_ARRAY or value.size() != expected_size:
		return false
	for component: Variant in value:
		if not _is_finite_number(component):
			return false
	return true


static func _is_finite_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	return is_finite(float(value))


static func _is_integer_number(value: Variant) -> bool:
	return _is_finite_number(value) and float(value) == floorf(float(value))


static func _has_keys(value: Dictionary, required_keys: Array[String]) -> bool:
	for key: String in required_keys:
		if not value.has(key):
			return false
	return true


static func _bounded_reason(reason: String) -> String:
	var bounded := reason.strip_edges()
	if bounded.is_empty():
		bounded = "unspecified"
	return bounded.left(64)


static func _active_profile_matches(configured: String, active: String) -> bool:
	if configured == "variable":
		return ["defensive", "balanced", "aggressive"].has(active)
	return configured == active


static func _validate_jsonl(payload: String) -> bool:
	if payload.is_empty():
		return true
	for line: String in payload.split("\n", false):
		var trimmed := line.strip_edges()
		if trimmed.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(trimmed)
		if typeof(parsed) != TYPE_DICTIONARY or not validate_dictionary(parsed):
			return false
	return true


static func _match_mode_for_profile(configured: String) -> String:
	return "human_vs_ai" if configured == "utility_baseline" else "offline_episode"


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
	push_error("Episode record received an unsupported AI difficulty.")
	return ""


static func _play_style_name(value: AIConfiguration.PlayStyle) -> String:
	match value:
		AIConfiguration.PlayStyle.DEFENSIVE:
			return "defensive"
		AIConfiguration.PlayStyle.BALANCED:
			return "balanced"
		AIConfiguration.PlayStyle.AGGRESSIVE:
			return "aggressive"
		AIConfiguration.PlayStyle.ADAPTIVE:
			return "adaptive"
	push_error("Episode record received an unsupported AI play style.")
	return ""


static func _player_id(manager: MatchManager, player: CharacterBody2D) -> String:
	if player == manager.player_1:
		return PlayerActionCatalog.PLAYER_ONE_PREFIX
	if player == manager.player_2:
		return PlayerActionCatalog.PLAYER_TWO_PREFIX
	return ""
