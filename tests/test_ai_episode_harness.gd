extends SceneTree

const EpisodeRecordScript = preload("res://src/models/ai/ai_episode_record.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_episode(episode_seed: int) -> RefCounted:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.target_score = 1
	manager.sets_to_win = 1
	manager.round_intermission = 0.05
	root.add_child(main_scene)
	await process_frame

	if not manager.set_match_mode(MatchManager.MatchMode.HUMAN_VS_AI):
		push_error("Episode harness could not select human-versus-AI mode.")
		return null
	var ai_controller: AIController = arena.get_node("AIController")
	if not ai_controller.activate():
		push_error("Episode harness could not activate the AI controller.")
		return null
	var level_manager: LevelManager = arena.get_node("LevelManager")
	if not level_manager.select_arena("primary-flat"):
		push_error("Episode harness could not select the configured arena.")
		return null
	if not manager.restart_match_with_seed(episode_seed):
		push_error("Episode harness rejected its deterministic seed.")
		return null
	paused = false

	for _frame in range(12):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if manager.match_state != MatchManager.MatchState.ACTIVE:
		push_error("Seeded episode did not enter active play.")
		return null
	if manager.active_episode_seed != episode_seed or not ai_controller.begin_episode_record():
		push_error("Episode harness could not begin a seeded record.")
		return null

	for _frame in range(600):
		if manager.match_state == MatchManager.MatchState.COMPLETE:
			break
		await physics_frame
	var record = ai_controller.last_completed_episode_record
	if record == null:
		push_error("Episode did not produce an authoritative terminal result.")
		return null
	main_scene.queue_free()
	await process_frame
	return record


func _run_test() -> void:
	var first_episode = await _run_episode(1)
	if not _expect(first_episode != null, "First seeded episode produced no record."):
		return
	var second_episode = await _run_episode(1)
	if not _expect(second_episode != null, "Second seeded episode produced no record."):
		return
	var first_record: Dictionary = first_episode.to_dictionary()
	var second_record: Dictionary = second_episode.to_dictionary()

	var first_start: Dictionary = first_record["initial_observation"].duplicate(true)
	var second_start: Dictionary = second_record["initial_observation"].duplicate(true)
	first_start.erase("physics_tick")
	second_start.erase("physics_tick")
	if not _expect(
		first_record["schema_version"] == EpisodeRecordScript.SCHEMA_VERSION
		and first_record["seed"] == second_record["seed"]
		and first_record["arena_id"] == second_record["arena_id"]
		and first_record["difficulty"] == second_record["difficulty"]
		and first_record["play_style"] == second_record["play_style"]
		and first_record["profile"] == "utility_baseline"
		and first_record["opponent_profile"] == "utility_baseline"
		and first_record["status"] == "complete"
		and first_record["finish_reason"] == "match_complete"
		and first_record["duration_ticks"] > 0
		and first_start == second_start,
		"Identically seeded episodes did not produce matching initial conditions."
	):
		return
	if not _expect(
		first_record["terminal_outcome"].has("winner_id")
		and first_record["terminal_outcome"].has("player_1_sets")
		and not first_start.has("winner_id")
		and not first_start.has("terminal_outcome")
		and first_record["decisions"].size() > 0
		and first_start["schema_version"] == AIObservation.SCHEMA_VERSION
		and first_start["match_mode"] == "human_vs_ai",
		"Episode record mixed future outcome labels into its initial observation."
	):
		return
	if not _expect(
		EpisodeRecordScript.validate_dictionary(first_record),
		"Valid recorded episode failed schema validation."
	):
		return
	var unsupported_schema: Dictionary = first_record.duplicate(true)
	unsupported_schema["schema_version"] = 99
	var invalid_command: Dictionary = first_record.duplicate(true)
	invalid_command["decisions"][0]["action"]["command"]["horizontal"] = 2.0
	var mismatched_profile: Dictionary = first_record.duplicate(true)
	mismatched_profile["decisions"][0]["action"]["profile"] = "aggressive"
	var missing_field: Dictionary = first_record.duplicate(true)
	missing_field["initial_observation"].erase("arena_id")
	var out_of_turn_action: Dictionary = first_record.duplicate(true)
	var out_of_turn_observation: Dictionary = (
		out_of_turn_action["decisions"][0]["observation"]
	)
	out_of_turn_observation["expected_balloon_player_id"] = (
		PlayerActionCatalog.PLAYER_ONE_PREFIX
	)
	out_of_turn_action["decisions"][0]["action"]["intent"] = "intercept"
	var incomplete_record: Dictionary = first_record.duplicate(true)
	incomplete_record["status"] = "incomplete"
	incomplete_record["finish_reason"] = "runner_frame_limit"
	incomplete_record["terminal_outcome"] = {}
	if not _expect(
		not EpisodeRecordScript.validate_dictionary(unsupported_schema)
		and not EpisodeRecordScript.validate_dictionary(invalid_command)
		and not EpisodeRecordScript.validate_dictionary(mismatched_profile)
		and not EpisodeRecordScript.validate_dictionary(missing_field),
		"Episode validation accepted an unsupported version or malformed/out-of-range data."
	):
		return
	if not _expect(
		not EpisodeRecordScript.validate_dictionary(out_of_turn_action),
		"Episode validation accepted an out-of-turn contact action."
	):
		return
	if not _expect(
		not EpisodeRecordScript.validate_dictionary(incomplete_record),
		"Incomplete episode was accepted as a valid complete match."
	):
		return
	var export_name := "test_%s.jsonl" % Time.get_ticks_usec()
	var export_path := ProjectSettings.globalize_path(
		"user://ai_episodes/%s" % export_name
	)
	var export_succeeded: bool = first_episode.append_to_local_file(export_name)
	if not _expect(
		export_succeeded and FileAccess.file_exists("user://ai_episodes/%s" % export_name),
		"Completed episode did not export to bounded local storage."
	):
		if FileAccess.file_exists("user://ai_episodes/%s" % export_name):
			DirAccess.remove_absolute(export_path)
		return
	var exported_record: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("user://ai_episodes/%s" % export_name).strip_edges()
	)
	if not _expect(
		typeof(exported_record) == TYPE_DICTIONARY
		and EpisodeRecordScript.validate_dictionary(exported_record),
		"Local JSONL export did not contain a valid versioned record."
	):
		DirAccess.remove_absolute(export_path)
		return
	var appended_existing_record: bool = first_episode.append_to_local_file(export_name)
	var exported_lines := FileAccess.get_file_as_string(
		"user://ai_episodes/%s" % export_name
	).split("\n", false)
	if not _expect(
		appended_existing_record
		and exported_lines.size() == 2
		and EpisodeRecordScript.validate_dictionary(JSON.parse_string(exported_lines[0]))
		and EpisodeRecordScript.validate_dictionary(JSON.parse_string(exported_lines[1])),
		"Episode export did not validate existing JSONL records before appending."
	):
		DirAccess.remove_absolute(export_path)
		return
	var corrupt_export := FileAccess.open(
		"user://ai_episodes/%s" % export_name,
		FileAccess.WRITE
	)
	if not _expect(corrupt_export != null, "Could not create the corrupt-export fixture."):
		return
	corrupt_export.store_line("{invalid json")
	corrupt_export.close()
	if not _expect(
		not first_episode.append_to_local_file(export_name),
		"Episode export appended to a corrupt existing JSONL file."
	):
		DirAccess.remove_absolute(export_path)
		return
	if not _expect(
		DirAccess.remove_absolute(export_path) == OK,
		"Episode export test file could not be removed."
	):
		return

	print("Seeded offline episodes reproduce initial conditions and record authoritative outcomes.")
	quit()
