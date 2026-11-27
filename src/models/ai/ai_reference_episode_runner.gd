class_name AIReferenceEpisodeRunner
extends Node

var status: String = "idle"
var last_error: String = ""
var episode_record: AIEpisodeRecord

var _arena: Node
var _player_1: PlayerController
var _player_2: PlayerController
var _balloon: BalloonController
var _match_manager: MatchManager
var _level_manager: LevelManager
var _sources: Dictionary = {}
var _policies: Dictionary = {}
var _previous_intents: Dictionary = {}
var _selected_player_id: String
var _seed: int
var _opponent_seed: int
var _profile: String
var _opponent_profile: String
var _decision_elapsed: float = 0.0
var _started: bool = false
var _owns_input_sources: bool = false


func start_episode(
	episode_seed: int,
	profile: String,
	controlled_player_id: String,
	opponent_profile: String = "balanced",
	arena_id: String = "primary-flat",
	paired_profile_seeds: bool = false
) -> bool:
	if _started or status != "idle":
		push_error("Reference episode runner can only be started once.")
		return false
	_arena = get_parent()
	if not is_instance_valid(_arena):
		return _discard_start("Reference episode runner must be attached to an arena.")
	_player_1 = _arena.get_node_or_null("Player1")
	_player_2 = _arena.get_node_or_null("Player2")
	_balloon = _arena.get_node_or_null("Balloon")
	_match_manager = _arena.get_node_or_null("MatchManager")
	_level_manager = _arena.get_node_or_null("LevelManager")
	if (
		_player_1 == null
		or _player_2 == null
		or _balloon == null
		or _match_manager == null
		or _level_manager == null
	):
		return _discard_start("Reference episode runner requires the complete arena scene.")
	if (
		episode_seed < 0
		or episode_seed >= AIEpisodeRecord.MAX_SAFE_SEED
		or not AIReferenceOpponent.PROFILE_NAMES.has(profile)
		or not AIReferenceOpponent.PROFILE_NAMES.has(opponent_profile)
		or not [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		].has(controlled_player_id)
	):
		return _discard_start("Reference episode configuration contains an invalid seed, profile, or player.")
	if (
		_match_manager.match_state == MatchManager.MatchState.ACTIVE
		or _match_manager.match_state == MatchManager.MatchState.ROUND_OVER
	):
		return _discard_start("Reference episode cannot take ownership during an active match.")
	if not _level_manager.select_arena(arena_id):
		return _discard_start("Reference episode could not select arena %s." % arena_id)
	if not _match_manager.set_match_mode(MatchManager.MatchMode.OFFLINE_EPISODE):
		return _discard_start("Reference episode could not select offline episode mode.")

	var built_in_controller: AIController = _arena.get_node_or_null("AIController")
	if built_in_controller != null:
		built_in_controller.deactivate()

	var source_1 := PlayerCommandInputSource.new()
	var source_2 := PlayerCommandInputSource.new()
	if not _player_1.input_reader.set_source(source_1):
		return _discard_start("Reference episode could not attach the Player 1 command source.")
	_owns_input_sources = true
	if not _player_2.input_reader.set_source(source_2):
		return _discard_start("Reference episode could not attach the Player 2 command source.")

	_seed = episode_seed
	_opponent_seed = episode_seed if paired_profile_seeds else episode_seed + 1
	_profile = profile
	_opponent_profile = opponent_profile
	_selected_player_id = controlled_player_id
	_sources = {
		PlayerActionCatalog.PLAYER_ONE_PREFIX: source_1,
		PlayerActionCatalog.PLAYER_TWO_PREFIX: source_2,
	}
	var other_player_id := (
		PlayerActionCatalog.PLAYER_TWO_PREFIX
		if controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX
		else PlayerActionCatalog.PLAYER_ONE_PREFIX
	)
	var primary_policy := AIReferenceOpponent.new()
	var opponent_policy := AIReferenceOpponent.new()
	if (
		not primary_policy.configure(
			profile,
			controlled_player_id,
			episode_seed
		)
		or not opponent_policy.configure(
			opponent_profile,
			other_player_id,
			_opponent_seed
		)
	):
		return _discard_start("Reference episode policy configuration failed.")
	_policies = {
		controlled_player_id: primary_policy,
		other_player_id: opponent_policy,
	}
	_match_manager.round_started.connect(_on_round_started)
	_match_manager.match_ended.connect(_on_match_ended)
	if not _match_manager.restart_match_with_seed(episode_seed):
		return _discard_start("Reference episode rejected its deterministic gameplay seed.")
	_started = true
	status = "running"
	return true


func is_finished() -> bool:
	return status == "complete" or status == "incomplete" or status == "discarded"


func mark_incomplete(reason: String) -> void:
	if status != "running":
		return
	last_error = reason
	if episode_record != null:
		episode_record.mark_incomplete(reason)
	status = "incomplete"
	_reset_sources()
	push_warning("Reference episode was not complete: %s." % reason)


func mark_discarded(reason: String) -> void:
	if status == "complete":
		push_error("A completed reference episode cannot be discarded.")
		return
	last_error = reason
	if episode_record != null:
		episode_record.mark_discarded(reason)
	status = "discarded"
	_reset_sources()
	push_error("Reference episode was discarded: %s." % reason)


func _physics_process(delta: float) -> void:
	if status != "running":
		return
	if _match_manager.match_state != MatchManager.MatchState.ACTIVE:
		return
	if not _match_manager.accepting_gameplay_input:
		_reset_sources()
		_decision_elapsed = 0.0
		return
	if episode_record == null:
		var initial_observation := _capture_observation(_selected_player_id)
		if initial_observation == null:
			mark_incomplete("initial_observation_invalid")
			return
		var initial_policy: AIReferenceOpponent = _policies[_selected_player_id]
		if not _begin_episode_record(initial_observation, initial_policy):
			mark_incomplete("initial_record_invalid")
			return

	_decision_elapsed += delta
	if _decision_elapsed < AIController.DECISION_INTERVAL_SECONDS:
		return
	_decision_elapsed = fmod(_decision_elapsed, AIController.DECISION_INTERVAL_SECONDS)
	_run_decisions()


func _run_decisions() -> void:
	for player_id: String in [
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.PLAYER_TWO_PREFIX,
	]:
		var observation := _capture_observation(player_id)
		if observation == null:
			mark_incomplete("decision_observation_invalid")
			return
		var prediction := AITrajectoryPredictor.predict(observation, _balloon)
		if prediction == null:
			mark_incomplete("trajectory_prediction_failed")
			return
		var policy: AIReferenceOpponent = _policies[player_id]
		var decision := policy.decide(observation, prediction)
		if decision == null or decision.selected_action == null:
			mark_incomplete("policy_decision_failed")
			return
		var action := decision.selected_action
		var command := action.to_player_command()
		if action.intent == _previous_intents.get(player_id, -1):
			if action.jump_pressed:
				command.just_pressed_actions.erase(PlayerActionCatalog.ACTION_JUMP)
			if action.dash_pressed:
				command.just_pressed_actions.erase(PlayerActionCatalog.ACTION_DASH)
		var source: PlayerCommandInputSource = _sources[player_id]
		source.submit(command)
		if not episode_record.append_decision(
			observation,
			action,
			command,
			policy.active_profile_name
		):
			mark_incomplete("decision_recording_failed")
			return
		_previous_intents[player_id] = action.intent


func _capture_observation(player_id: String) -> AIObservation:
	return AIObservation.capture(
		_player_1,
		_player_2,
		_balloon,
		_match_manager,
		_level_manager.get_selected_arena(),
		player_id
	)


func _on_round_started(round_number: int, _server: CharacterBody2D) -> void:
	_previous_intents.clear()
	_decision_elapsed = 0.0
	_reset_sources()
	if round_number > 1:
		for policy: AIReferenceOpponent in _policies.values():
			policy.begin_round()


func _on_match_ended(_winner: CharacterBody2D) -> void:
	if episode_record == null:
		mark_incomplete("match_ended_before_recording")
		return
	if not episode_record.complete_from(_match_manager):
		mark_incomplete("authoritative_match_completion_rejected")
		return
	status = "complete"
	_reset_sources()


func _reset_sources() -> void:
	for source: PlayerCommandInputSource in _sources.values():
		source.reset()


func _discard_start(reason: String) -> bool:
	last_error = reason
	status = "discarded"
	if _owns_input_sources:
		if is_instance_valid(_player_1):
			_player_1.use_keyboard_input_source()
		if is_instance_valid(_player_2):
			_player_2.use_keyboard_input_source()
		_owns_input_sources = false
	if (
		is_instance_valid(_match_manager)
		and _match_manager.match_state != MatchManager.MatchState.ACTIVE
		and _match_manager.match_state != MatchManager.MatchState.ROUND_OVER
	):
		_match_manager.set_match_mode(MatchManager.MatchMode.LOCAL_TWO_PLAYER)
	push_error(reason)
	return false


func _begin_episode_record(
	observation: AIObservation,
	policy: AIReferenceOpponent
) -> bool:
	episode_record = AIEpisodeRecord.new()
	return episode_record.capture_start(
		_seed,
		observation,
		policy.configuration(),
		_profile,
		_opponent_profile,
		_opponent_seed
	)
