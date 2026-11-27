extends SceneTree

const EpisodeRecordScript = preload("res://src/models/ai/ai_episode_record.gd")
const EpisodeRunnerScript = preload(
	"res://src/models/ai/ai_reference_episode_runner.gd"
)

var _valid_episodes: int = 0
var _profile_counts: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_episode(profile: String, player_id: String, episode_seed: int) -> Dictionary:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	paused = false
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.target_score = 1
	manager.sets_to_win = 1
	manager.round_intermission = 0.02
	var runner = EpisodeRunnerScript.new()
	arena.add_child(runner)
	if not runner.start_episode(
		episode_seed,
		profile,
		player_id,
		"balanced",
		"primary-flat"
	):
		main_scene.queue_free()
		await process_frame
		return {"status": "discarded", "error": runner.last_error}

	for _frame in range(3600):
		if runner.is_finished():
			break
		await physics_frame
	var result := {
		"status": runner.status,
		"record": runner.episode_record,
		"error": runner.last_error,
		"match_state": manager.match_state,
		"player_1_score": manager.player_1_score,
		"player_2_score": manager.player_2_score,
		"player_1_sets": manager.player_1_sets,
		"player_2_sets": manager.player_2_sets,
		"expected_player": (
			PlayerActionCatalog.PLAYER_ONE_PREFIX
			if manager.expected_balloon_player == manager.player_1
			else PlayerActionCatalog.PLAYER_TWO_PREFIX
		),
		"recorded_decisions": (
			runner.episode_record.decisions.size()
			if runner.episode_record != null
			else 0
		),
	}
	if not runner.is_finished():
		runner.mark_incomplete("test_frame_limit")
		result["status"] = runner.status
		result["error"] = runner.last_error
	main_scene.queue_free()
	await process_frame
	return result


func _decision_fingerprint(record: Dictionary) -> Array[Dictionary]:
	var fingerprint: Array[Dictionary] = []
	for decision: Dictionary in record["decisions"]:
		var observation: Dictionary = decision["observation"]
		var action: Dictionary = decision["action"]
		fingerprint.append({
			"player": observation["controlled_player_id"],
			"profile": action["profile"],
			"intent": action["intent"],
			"command": action["command"],
		})
	return fingerprint


func _run_test() -> void:
	var policies: Array[AIReferenceOpponent] = []
	for profile: String in ["defensive", "aggressive", "balanced", "variable"]:
		var policy := AIReferenceOpponent.new()
		if not _expect(
			policy.configure(profile, PlayerActionCatalog.PLAYER_TWO_PREFIX, 19),
			"Reference opponent rejected profile %s." % profile
		):
			return
		policies.append(policy)
	if not _expect(
		policies[0].configuration().play_style == AIConfiguration.PlayStyle.DEFENSIVE
		and policies[1].configuration().play_style == AIConfiguration.PlayStyle.AGGRESSIVE
		and policies[2].configuration().play_style == AIConfiguration.PlayStyle.BALANCED
		and ["defensive", "balanced", "aggressive"].has(policies[3].active_profile_name),
		"Reference profiles did not map to the documented utility priorities."
	):
		return

	var variable_styles_by_seed: Dictionary = {}
	for episode_seed in range(16):
		var variable_policy := AIReferenceOpponent.new()
		variable_policy.configure(
			"variable",
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			episode_seed
		)
		variable_styles_by_seed[variable_policy.active_profile_name] = true
	if not _expect(
		variable_styles_by_seed.size() > 1,
		"Different variable-profile seeds did not explore more than one priority."
	):
		return

	var first_result := await _run_episode(
		"variable",
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		404
	)
	if not _expect(
		first_result["status"] == "complete",
		"First seeded reference match did not finish: %s (state %s, score %s-%s, sets %s-%s, turn %s, decisions %s)."
			% [
				first_result["error"],
				first_result["match_state"],
				first_result["player_1_score"],
				first_result["player_2_score"],
				first_result["player_1_sets"],
				first_result["player_2_sets"],
				first_result["expected_player"],
				first_result["recorded_decisions"],
			]
	):
		return
	var first_record: AIEpisodeRecord = first_result["record"]
	var first_data: Dictionary = first_record.to_dictionary()
	if not _expect(
		first_record.is_complete
		and EpisodeRecordScript.validate_dictionary(first_data)
		and first_data["profile"] == "variable"
		and first_data["controlled_player_id"] == PlayerActionCatalog.PLAYER_ONE_PREFIX
		and first_data["initial_observation"]["match_mode"] == "offline_episode"
		and first_data["terminal_outcome"]["winner_id"] in [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		],
		"Reference episode record omitted its profile, side, or authoritative result."
	):
		return
	var player_decision_counts := {
		PlayerActionCatalog.PLAYER_ONE_PREFIX: 0,
		PlayerActionCatalog.PLAYER_TWO_PREFIX: 0,
	}
	for decision: Dictionary in first_data["decisions"]:
		var observation: Dictionary = decision["observation"]
		var action: Dictionary = decision["action"]
		player_decision_counts[observation["controlled_player_id"]] += 1
		if observation["expected_balloon_player_id"] != observation["controlled_player_id"]:
			if not _expect(
				not [
					"intercept",
					"return",
					"jump_intercept",
					"dash_intercept",
				].has(action["intent"]),
				"Reference opponent selected an out-of-turn contact action."
			):
				return
	if not _expect(
		player_decision_counts[PlayerActionCatalog.PLAYER_ONE_PREFIX] > 0
		and player_decision_counts[PlayerActionCatalog.PLAYER_TWO_PREFIX] > 0
		and first_data["duration_ticks"] > 0
		and first_data["finish_reason"] == "match_complete",
		"Episode did not record both players' decisions and a valid match duration."
	):
		return
	_valid_episodes += 1
	_profile_counts["variable"] = 1

	var repeated_result := await _run_episode(
		"variable",
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		404
	)
	if not _expect(
		repeated_result["status"] == "complete",
		"Repeated seeded reference match did not finish."
	):
		return
	var repeated_record: AIEpisodeRecord = repeated_result["record"]
	var repeated_data := repeated_record.to_dictionary()
	var first_start: Dictionary = first_data["initial_observation"].duplicate(true)
	var repeated_start: Dictionary = repeated_data["initial_observation"].duplicate(true)
	first_start.erase("physics_tick")
	repeated_start.erase("physics_tick")
	if not _expect(
		first_start == repeated_start
		and _decision_fingerprint(first_data) == _decision_fingerprint(repeated_data),
		"Same-seed reference episodes did not reproduce their conditions and commands."
	):
		return
	_valid_episodes += 1
	_profile_counts["variable"] += 1

	for profile: String in ["defensive", "aggressive", "balanced"]:
		for side: String in [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		]:
			var profile_result := await _run_episode(
				profile,
				side,
				700 + _valid_episodes
			)
			if not _expect(
				profile_result["status"] == "complete",
				"%s profile on %s failed: %s."
					% [profile, side, profile_result["error"]]
			):
				return
			var profile_record: AIEpisodeRecord = profile_result["record"]
			var profile_data := profile_record.to_dictionary()
			if not _expect(
				EpisodeRecordScript.validate_dictionary(profile_data)
				and profile_data["profile"] == profile
				and profile_data["controlled_player_id"] == side,
				"%s profile episode failed validation or side ownership." % profile
			):
				return
			_valid_episodes += 1
			_profile_counts[profile] = int(_profile_counts.get(profile, 0)) + 1

	var incomplete_record := first_data.duplicate(true)
	incomplete_record["status"] = "incomplete"
	incomplete_record["finish_reason"] = "test_frame_limit"
	incomplete_record["terminal_outcome"] = {}
	if not _expect(
		not EpisodeRecordScript.validate_dictionary(incomplete_record),
		"Incomplete or corrupt episode data was accepted as exportable."
	):
		return

	var incomplete_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(incomplete_scene)
	await process_frame
	paused = false
	var incomplete_arena: Node = incomplete_scene.get_node("Arena")
	var incomplete_manager: MatchManager = incomplete_arena.get_node("MatchManager")
	incomplete_manager.target_score = 1
	incomplete_manager.sets_to_win = 1
	var incomplete_runner = EpisodeRunnerScript.new()
	incomplete_arena.add_child(incomplete_runner)
	if not _expect(
		incomplete_runner.start_episode(
			990,
			"defensive",
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
			"balanced",
			"primary-flat"
		),
		"Could not start the incomplete-run classification check."
	):
		return
	for _frame in range(180):
		if (
			incomplete_runner.episode_record != null
			and not incomplete_runner.episode_record.decisions.is_empty()
		):
			break
		await physics_frame
	var incomplete_record_object: AIEpisodeRecord = incomplete_runner.episode_record
	if not _expect(
		incomplete_record_object != null and not incomplete_record_object.decisions.is_empty(),
		"Incomplete-run check did not reach a recorded decision."
	):
		return
	incomplete_runner.mark_incomplete("test_abort")
	var incomplete_file := "incomplete_%s.jsonl" % Time.get_ticks_usec()
	if not _expect(
		incomplete_runner.status == "incomplete"
		and incomplete_record_object.status == "incomplete"
		and not incomplete_record_object.is_complete
		and not incomplete_record_object.append_to_local_file(incomplete_file)
		and not FileAccess.file_exists("user://ai_episodes/%s" % incomplete_file),
		"Incomplete reference run was not kept separate from valid exports."
	):
		return
	incomplete_scene.queue_free()
	await process_frame

	print(
		"Reference episodes: %s authoritative complete and valid by schema; 1 incomplete correctly rejected; profiles=%s."
		% [_valid_episodes, JSON.stringify(_profile_counts)]
	)
	quit()
