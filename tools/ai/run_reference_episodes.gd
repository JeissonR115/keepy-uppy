extends SceneTree

const PROFILE_ORDER := ["defensive", "aggressive", "balanced", "variable"]
const EpisodeRunnerScript = preload(
	"res://src/models/ai/ai_reference_episode_runner.gd"
)

var _valid_count: int = 0
var _incomplete_count: int = 0
var _discarded_count: int = 0
var _attempted_profile_counts: Dictionary = {}
var _valid_profile_counts: Dictionary = {}
var _action_counts: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var options := _parse_options(OS.get_cmdline_user_args())
	if options.is_empty():
		_print_usage()
		quit(2)
		return

	var count: int = options["count"]
	for episode_index in range(count):
		var profile := String(options["profile"])
		if profile == "all":
			profile = PROFILE_ORDER[episode_index % PROFILE_ORDER.size()]
		_attempted_profile_counts[profile] = (
			int(_attempted_profile_counts.get(profile, 0)) + 1
		)
		var seed := int(options["seed"]) + episode_index
		await _run_episode(
			seed,
			profile,
			String(options["side"]),
			String(options["opponent_profile"]),
			String(options["arena"]),
			String(options["output"]),
			int(options["max_frames"]),
			int(options["target_score"]),
			int(options["sets_to_win"]),
			bool(options["paired_profile_seeds"])
		)

	var report := {
		"valid_complete_episodes": _valid_count,
		"incomplete_episodes": _incomplete_count,
		"discarded_episodes": _discarded_count,
		"attempted_profile_counts": _attempted_profile_counts,
		"valid_profile_counts": _valid_profile_counts,
		"recorded_active_action_counts": _action_counts,
		"dataset_assessment": "reference_heuristics_only_not_training_ready",
	}
	print(JSON.stringify(report))
	quit(0 if _incomplete_count == 0 and _discarded_count == 0 else 1)


func _run_episode(
	episode_seed: int,
	profile: String,
	controlled_player_id: String,
	opponent_profile: String,
	arena_id: String,
	output_name: String,
	max_frames: int,
	target_score: int,
	sets_to_win: int,
	paired_profile_seeds: bool
) -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	paused = false
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.target_score = target_score
	manager.sets_to_win = sets_to_win
	var runner = EpisodeRunnerScript.new()
	arena.add_child(runner)
	if not runner.start_episode(
		episode_seed,
		profile,
		controlled_player_id,
		opponent_profile,
		arena_id,
		paired_profile_seeds
	):
		_discarded_count += 1
		print("Discarded seed %s (%s): %s" % [episode_seed, profile, runner.last_error])
		main_scene.queue_free()
		await process_frame
		return

	for _frame in range(max_frames):
		if runner.is_finished():
			break
		await physics_frame
	if not runner.is_finished():
		runner.mark_incomplete("runner_frame_limit")
	if runner.status != "complete":
		if runner.status == "discarded":
			_discarded_count += 1
		else:
			_incomplete_count += 1
		print(
			"Episode %s (%s) %s: %s"
			% [episode_seed, profile, runner.status, runner.last_error]
		)
		main_scene.queue_free()
		await process_frame
		return

	var record: AIEpisodeRecord = runner.episode_record
	var record_data := record.to_dictionary()
	if not AIEpisodeRecord.validate_dictionary(record_data):
		_discarded_count += 1
		print("Discarded seed %s (%s): record validation failed." % [episode_seed, profile])
		main_scene.queue_free()
		await process_frame
		return
	if not record.append_to_local_file(output_name):
		_discarded_count += 1
		print("Discarded seed %s (%s): episode export failed." % [episode_seed, profile])
		main_scene.queue_free()
		await process_frame
		return

	_valid_count += 1
	_valid_profile_counts[profile] = int(_valid_profile_counts.get(profile, 0)) + 1
	for decision: Dictionary in record.decisions:
		var action: Dictionary = decision["action"]
		var key := "%s:%s" % [action["profile"], action["intent"]]
		_action_counts[key] = int(_action_counts.get(key, 0)) + 1
	print(
		"Recorded seed %s (%s, %s): %s decisions, winner %s"
		% [
			episode_seed,
			profile,
			controlled_player_id,
			record.decisions.size(),
			record.terminal_outcome["winner_id"],
		]
	)
	main_scene.queue_free()
	await process_frame


func _parse_options(arguments: PackedStringArray) -> Dictionary:
	var options := {
		"profile": "all",
		"side": PlayerActionCatalog.PLAYER_TWO_PREFIX,
		"opponent_profile": "balanced",
		"seed": 1,
		"count": 4,
		"arena": "primary-flat",
		"output": "reference_episodes.jsonl",
		"max_frames": 18000,
		"target_score": 5,
		"sets_to_win": 3,
		"paired_profile_seeds": false,
	}
	var index := 0
	while index < arguments.size():
		var key := arguments[index]
		if index + 1 >= arguments.size():
			return {}
		var value := arguments[index + 1]
		match key:
			"--profile":
				options["profile"] = value
			"--side":
				options["side"] = value
			"--opponent-profile":
				options["opponent_profile"] = value
			"--seed":
				options["seed"] = value.to_int()
			"--count":
				options["count"] = value.to_int()
			"--arena":
				options["arena"] = value
			"--output":
				options["output"] = value
			"--max-frames":
				options["max_frames"] = value.to_int()
			"--target-score":
				options["target_score"] = value.to_int()
			"--sets-to-win":
				options["sets_to_win"] = value.to_int()
			"--paired-profile-seeds":
				if not ["true", "false"].has(value.to_lower()):
					return {}
				options["paired_profile_seeds"] = value.to_lower() == "true"
			_:
				return {}
		index += 2

	if (
		(options["profile"] != "all" and not PROFILE_ORDER.has(options["profile"]))
		or not PROFILE_ORDER.has(options["opponent_profile"])
		or not [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		].has(options["side"])
		or int(options["seed"]) < 0
		or int(options["count"]) < 1
		or int(options["count"]) > 256
		or int(options["max_frames"]) < 1
		or int(options["target_score"]) < 1
		or int(options["target_score"]) > 99
		or int(options["sets_to_win"]) < 1
		or int(options["sets_to_win"]) > 99
		or not String(options["output"]).is_valid_filename()
		or not String(options["output"]).ends_with(".jsonl")
		or String(options["output"]).length() > 80
	):
		return {}
	return options


func _print_usage() -> void:
	push_error(
		"Usage: godot --headless --path . --script res://tools/ai/run_reference_episodes.gd "
		+ "-- [--profile all|defensive|aggressive|balanced|variable] "
		+ "[--side player_1|player_2] [--opponent-profile defensive|aggressive|balanced|variable] "
		+ "[--seed N] [--count N] [--arena ID] [--output FILE.jsonl] "
		+ "[--max-frames N] [--target-score N] [--sets-to-win N]"
		+ " [--paired-profile-seeds true|false]"
	)
