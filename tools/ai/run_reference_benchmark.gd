extends SceneTree

const DEFAULT_ARENA_CATALOG := preload("res://src/resources/arena_catalog.tres")
const MAIN_SCENE := preload("res://src/scenes/main/main.tscn")

var _results: Array[Dictionary] = []
var _plan: Dictionary
var _options: Dictionary


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_options = _parse_options(OS.get_cmdline_user_args())
	if _options.is_empty():
		_print_usage()
		quit(2)
		return
	var arena_ids := AIBenchmarkProtocol.registered_arena_ids(DEFAULT_ARENA_CATALOG)
	_plan = AIBenchmarkProtocol.build_plan(
		String(_options["split"]),
		int(_options["seeds_per_cell"]),
		arena_ids,
		int(_options["target_score"]),
		int(_options["sets_to_win"])
	)
	if not _plan.get("ok", false) or not AIBenchmarkProtocol.validate_plan(_plan):
		push_error(String(_plan.get("error", "Benchmark plan validation failed.")))
		quit(2)
		return

	for cell: Dictionary in _plan["cells"]:
		await _run_cell(cell)

	var report := AIBenchmarkStatistics.build_report(
		_plan,
		_results,
		Engine.get_version_info()["string"]
	)
	if report.has("ok") and not report["ok"]:
		quit(1)
		return
	if not _write_report(report):
		quit(1)
		return
	print(JSON.stringify({
		"report": _report_path(),
		"split": report["split"],
		"assessment": report["assessment"],
		"planned_matches": report["planned_matches"],
		"result_counts": report["result_counts"],
		"arena_count": report["arena_ids"].size(),
		"profile_count": report["profile_order"].size(),
		"smoke_only": report["smoke_only"],
	}))
	var result_counts: Dictionary = report["result_counts"]
	quit(0 if int(result_counts["incomplete"]) == 0 and int(result_counts["discarded"]) == 0 else 1)


func _run_cell(cell: Dictionary) -> void:
	var main_scene: Node = MAIN_SCENE.instantiate()
	root.add_child(main_scene)
	await process_frame
	paused = false
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.target_score = int(cell["target_score"])
	manager.sets_to_win = int(cell["sets_to_win"])
	var observer := AIBenchmarkMatchObserver.new()
	if not observer.attach(
		manager,
		int(cell["seed"]),
		String(cell["arena_id"]),
		String(cell["player_1_profile"]),
		String(cell["player_2_profile"])
	):
		_results.append(_failed_result(cell, "discarded", "observer_setup_failed"))
		await _free_scene(main_scene)
		return

	var runner := AIReferenceEpisodeRunner.new()
	arena.add_child(runner)
	var started := runner.start_episode(
		int(cell["seed"]),
		String(cell["player_1_profile"]),
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		String(cell["player_2_profile"]),
		String(cell["arena_id"]),
		true
	)
	if not started:
		_results.append(_failed_result(cell, "discarded", runner.last_error))
		observer.detach()
		await _free_scene(main_scene)
		return

	for _frame in range(int(_options["max_frames"])):
		if runner.is_finished():
			break
		await physics_frame
	if not runner.is_finished():
		runner.mark_incomplete("benchmark_frame_limit")
	if runner.status != "complete":
		_results.append(_failed_result(cell, runner.status, runner.last_error))
		observer.detach()
		await _free_scene(main_scene)
		return

	var summary := observer.make_complete_summary(
		runner.episode_record,
		int(cell["target_score"]),
		int(cell["sets_to_win"]),
		String(_plan["split"])
	)
	if summary.is_empty():
		_results.append(_failed_result(cell, "discarded", "complete_summary_validation_failed"))
	else:
		_results.append(summary)
	observer.detach()
	await _free_scene(main_scene)


func _failed_result(cell: Dictionary, result_status: String, reason: String) -> Dictionary:
	var bounded_reason := reason.left(128) if not reason.is_empty() else "unspecified_failure"
	return {
		"schema_version": AIBenchmarkMatchObserver.SCHEMA_VERSION,
		"status": result_status if ["incomplete", "discarded"].has(result_status) else "discarded",
		"split": _plan["split"],
		"seed": cell["seed"],
		"arena_id": cell["arena_id"],
		"player_1_profile": cell["player_1_profile"],
		"player_2_profile": cell["player_2_profile"],
		"target_score": cell["target_score"],
		"sets_to_win": cell["sets_to_win"],
		"reason": bounded_reason,
	}


func _free_scene(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _write_report(report: Dictionary) -> bool:
	var payload := JSON.stringify(report)
	if payload.to_utf8_buffer().size() > AIBenchmarkProtocol.MAX_REPORT_BYTES:
		push_error("Benchmark report exceeds its configured local size bound.")
		return false
	var directory_path := "user://ai_benchmarks/%s" % _options["split"]
	var absolute_directory := ProjectSettings.globalize_path(directory_path)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_directory)
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("Could not create the local benchmark output directory.")
		return false
	var path := _report_path()
	if FileAccess.file_exists(path):
		push_error("Benchmark report already exists; choose a different run name.")
		return false
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		push_error("Could not create the local benchmark report.")
		return false
	output.store_string(payload)
	output.flush()
	var write_error := output.get_error()
	output.close()
	if write_error != OK:
		push_error("Writing the local benchmark report failed.")
		return false
	return true


func _report_path() -> String:
	return "user://ai_benchmarks/%s/%s.json" % [
		_options["split"],
		_options["run_name"],
	]


func _parse_options(arguments: PackedStringArray) -> Dictionary:
	var options := {
		"split": "development",
		"seeds_per_cell": AIBenchmarkProtocol.DEFAULT_SEEDS_PER_CELL,
		"run_name": "",
		"max_frames": 18000,
		"target_score": AIBenchmarkProtocol.DEFAULT_TARGET_SCORE,
		"sets_to_win": AIBenchmarkProtocol.DEFAULT_SETS_TO_WIN,
	}
	var index := 0
	while index < arguments.size():
		if index + 1 >= arguments.size():
			return {}
		var key := arguments[index]
		var value := arguments[index + 1]
		match key:
			"--split":
				options["split"] = value
			"--seeds-per-cell":
				options["seeds_per_cell"] = value.to_int()
			"--run-name":
				options["run_name"] = value
			"--max-frames":
				options["max_frames"] = value.to_int()
			"--target-score":
				options["target_score"] = value.to_int()
			"--sets-to-win":
				options["sets_to_win"] = value.to_int()
			_:
				return {}
		index += 2
	if String(options["run_name"]).is_empty():
		options["run_name"] = "benchmark_%s_%d" % [
			options["split"],
			Time.get_ticks_usec(),
		]
	if (
		not ["development", "held_out"].has(options["split"])
		or int(options["seeds_per_cell"]) < 1
		or int(options["seeds_per_cell"]) > AIBenchmarkProtocol.SEEDS_PER_SPLIT
		or int(options["max_frames"]) < 1
		or int(options["target_score"]) < 1
		or int(options["target_score"]) > 99
		or int(options["sets_to_win"]) < 1
		or int(options["sets_to_win"]) > 99
		or not String(options["run_name"]).is_valid_filename()
		or String(options["run_name"]).length() > 80
	):
		return {}
	return options


func _print_usage() -> void:
	push_error(
		"Usage: godot --headless --path . --script res://tools/ai/run_reference_benchmark.gd "
		+ "-- [--split development|held_out] [--seeds-per-cell 1..64] "
		+ "[--run-name NAME] [--max-frames N] [--target-score N] [--sets-to-win N]"
	)
