extends SceneTree

const ARENA_CATALOG := preload("res://src/resources/arena_catalog.tres")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var arena_ids := AIBenchmarkProtocol.registered_arena_ids(ARENA_CATALOG)
	if not _expect(
		arena_ids.size() >= 4
		and ["primary-flat", "hazard-arena", "classic", "sky-towers"].all(
			func(arena_id: String) -> bool: return arena_ids.has(arena_id)
		),
		"Benchmark arena discovery omitted a registered arena."
	):
		return

	var development_seeds := AIBenchmarkProtocol.seed_pool("development")
	var held_out_seeds := AIBenchmarkProtocol.seed_pool("held_out")
	if not _expect(
		development_seeds.size() == 64
		and held_out_seeds.size() == 64
		and development_seeds[0] == 10000
		and held_out_seeds[0] == 90000
		and development_seeds.filter(func(seed: int) -> bool: return held_out_seeds.has(seed))
			.is_empty()
		and AIBenchmarkProtocol.seed_pool("other").is_empty(),
		"Benchmark seed pools were invalid or overlapping."
	):
		return
	var coin_toss_rng := RandomNumberGenerator.new()
	var development_opening_servers := [0, 0]
	for seed in development_seeds.slice(0, AIBenchmarkProtocol.DEFAULT_SEEDS_PER_CELL):
		coin_toss_rng.seed = seed
		development_opening_servers[coin_toss_rng.randi_range(0, 1)] += 1
	if not _expect(
		mini(development_opening_servers[0], development_opening_servers[1])
			>= AIBenchmarkProtocol.DEFAULT_SEEDS_PER_CELL * 0.25,
		"Default development seed sample does not balance opening-server outcomes."
	):
		return

	var full_plan := AIBenchmarkProtocol.build_plan(
		"development",
		AIBenchmarkProtocol.DEFAULT_SEEDS_PER_CELL,
		arena_ids
	)
	if not _expect(
		AIBenchmarkProtocol.validate_plan(full_plan)
		and full_plan["cells"].size() == 30 * arena_ids.size() * 16
		and not full_plan["smoke_only"],
		"Full benchmark plan did not cover the expected profile/arena/seed matrix."
	):
		return
	var seen_pairings: Dictionary = {}
	for cell: Dictionary in full_plan["cells"]:
		seen_pairings["%s|%s" % [
			cell["player_1_profile"],
			cell["player_2_profile"],
		]] = true
	if not _expect(
		seen_pairings.size() == 16
		and seen_pairings.has("defensive|defensive")
		and seen_pairings.has("variable|aggressive")
		and not AIBenchmarkProtocol.build_plan("held_out", 65, arena_ids).get("ok", false),
		"Benchmark plan omitted self-play, reversed sides, or invalid-limit reporting."
	):
		return
	var invalid_plan := AIBenchmarkProtocol.build_plan("development", 65, arena_ids)
	if not _expect(
		not invalid_plan.get("ok", false),
		"Benchmark accepted more seeds than its reserved pool."
	):
		return

	var smoke_plan := AIBenchmarkProtocol.build_plan(
		"development",
		1,
		["primary-flat"],
		1,
		1
	)
	if not _expect(
		AIBenchmarkProtocol.validate_plan(smoke_plan)
		and smoke_plan["cells"].size() == 16
		and smoke_plan["smoke_only"],
		"Reduced-format smoke plan was not marked as smoke-only."
	):
		return

	var results: Array[Dictionary] = []
	for cell: Dictionary in smoke_plan["cells"]:
		results.append(_complete_result_fixture(cell))
	var corrupt_result: Dictionary = results[0].duplicate(true)
	corrupt_result["seed"] = held_out_seeds[0]
	if not _expect(
		AIBenchmarkMatchObserver.validate_summary(results[0])
		and not AIBenchmarkMatchObserver.validate_summary(corrupt_result),
		"Benchmark summary validation accepted a held-out seed in development data."
	):
		return
	var report := AIBenchmarkStatistics.build_report(
		smoke_plan,
		results,
		"Godot test"
	)
	if not _expect(
		report.has("assessment")
		and report["assessment"] == "smoke_only"
		and report["planned_matches"] == 16
		and report["result_counts"]["complete"] == 16
		and report["result_counts"]["incomplete"] == 0
		and report["by_ordered_cell"].size() == 16
		and report["head_to_head"].size() == 6
		and report["self_play"].size() == 4,
		"Benchmark aggregation did not preserve the complete matchup matrix."
	):
		return
	var aggressive_profile: Dictionary = report["by_profile"].filter(
		func(profile: Dictionary) -> bool: return profile["profile"] == "aggressive"
	)[0]
	if not _expect(
		aggressive_profile["matches"] == 6
		and aggressive_profile["wins"] == 6
		and aggressive_profile["points_awarded"] == 6
		and aggressive_profile["points_conceded"] == 0
		and aggressive_profile["downward_faults"] == 0
		and aggressive_profile["per_match_average"]["points_awarded"] == 1.0
		and aggressive_profile["by_side"]["player_1"]["matches"] == 3
		and aggressive_profile["by_side"]["player_2"]["matches"] == 3
		and report["head_to_head"][0]["classification"] == "smoke_only",
		"Profile, point, fault, or head-to-head statistics were aggregated incorrectly."
	):
		return
	var interval := AIBenchmarkStatistics.wilson_interval(10, 20)
	if not _expect(
		float(interval["lower"]) < 0.5
		and float(interval["upper"]) > 0.5
		and interval["method"] == "wilson_score",
		"Win-rate uncertainty was not reported as a Wilson interval."
	):
		return

	var incomplete_results := results.duplicate(true)
	incomplete_results[0] = _incomplete_result(smoke_plan["cells"][0])
	var incomplete_report := AIBenchmarkStatistics.build_report(
		smoke_plan,
		incomplete_results,
		"Godot test"
	)
	var incomplete_group: Dictionary = incomplete_report["by_ordered_cell"].filter(
		func(group: Dictionary) -> bool:
			return (
				group["arena_id"] == incomplete_results[0]["arena_id"]
				and group["player_1_profile"] == incomplete_results[0]["player_1_profile"]
				and group["player_2_profile"] == incomplete_results[0]["player_2_profile"]
			)
	)[0]
	if not _expect(
		incomplete_report.has("result_counts")
		and incomplete_report["result_counts"]["complete"] == 15
		and incomplete_report["result_counts"]["incomplete"] == 1
		and incomplete_group["valid_matches"] == 0,
		"Incomplete benchmark records were included in valid aggregates."
	):
		return

	var mismatched_results := results.duplicate(true)
	mismatched_results[1]["initial_observation"]["player_1_position"] = [1.0, 2.0]
	var mismatched_report := AIBenchmarkStatistics.build_report(
		smoke_plan,
		mismatched_results,
		"Godot test"
	)
	if not _expect(
		mismatched_report.has("result_counts")
		and mismatched_report["result_counts"]["complete"] == 15
		and mismatched_report["result_counts"]["discarded"] == 1
		and mismatched_report["episodes"][1]["reason"] == "initial_conditions_mismatch",
		"Benchmark aggregated matches with mismatched initial conditions."
	):
		return

	print("Benchmark matrix, seed split, smoke classification, and aggregation checks passed.")
	quit()


func _complete_result_fixture(cell: Dictionary) -> Dictionary:
	var winner_id := "player_1"
	if cell["player_2_profile"] == "aggressive":
		winner_id = "player_2"
	elif cell["player_1_profile"] != "aggressive":
		winner_id = "player_2"
	var winner_sets := 1 if winner_id == "player_1" else 0
	var loser_sets := 1 if winner_id == "player_2" else 0
	return {
		"schema_version": AIBenchmarkMatchObserver.SCHEMA_VERSION,
		"status": "complete",
		"split": "development",
		"seed": cell["seed"],
		"arena_id": cell["arena_id"],
		"player_1_profile": cell["player_1_profile"],
		"player_2_profile": cell["player_2_profile"],
		"player_1_id": "player_1",
		"player_2_id": "player_2",
		"target_score": cell["target_score"],
		"sets_to_win": cell["sets_to_win"],
		"smoke_only": true,
		"record_schema_version": AIEpisodeRecord.SCHEMA_VERSION,
		"observation_schema_version": AIObservation.SCHEMA_VERSION,
		"policy_seed_mode": "shared_match_seed",
		"initial_observation": _initial_observation(cell),
		"coin_toss_result": "HEADS",
		"opening_server_id": "player_1",
		"match_winner_id": winner_id,
		"terminal_outcome": {
			"winner_id": winner_id,
			"player_1_sets": winner_sets,
			"player_2_sets": loser_sets,
		},
		"duration_ticks": 120,
		"decision_count": 2,
		"action_counts_by_player": {
			"player_1": _empty_action_counts(),
			"player_2": _empty_action_counts(),
		},
		"events": [
			{
				"type": "point_awarded",
				"physics_tick": 80,
				"round_number": 1,
				"point_winner_id": winner_id,
				"player_1_score": winner_sets,
				"player_2_score": loser_sets,
				"round_end_reason": "ball_grounded",
				"faulting_player_id": "",
			},
			{
				"type": "set_won",
				"physics_tick": 80,
				"round_number": 1,
				"set_winner_id": winner_id,
				"player_1_set_score": winner_sets,
				"player_2_set_score": loser_sets,
				"player_1_sets": winner_sets,
				"player_2_sets": loser_sets,
			},
		],
	}


func _incomplete_result(cell: Dictionary) -> Dictionary:
	return {
		"schema_version": AIBenchmarkMatchObserver.SCHEMA_VERSION,
		"status": "incomplete",
		"split": "development",
		"seed": cell["seed"],
		"arena_id": cell["arena_id"],
		"player_1_profile": cell["player_1_profile"],
		"player_2_profile": cell["player_2_profile"],
		"target_score": cell["target_score"],
		"sets_to_win": cell["sets_to_win"],
		"reason": "test_frame_limit",
	}


func _empty_action_counts() -> Dictionary:
	return {
		"intents": {"wait": 1},
		"jump_press_commands": 0,
		"jump_hold_commands": 0,
		"dash_press_commands": 0,
	}


func _initial_observation(cell: Dictionary) -> Dictionary:
	var observation: Dictionary = {}
	var vector_fields := [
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
	]
	var boolean_fields := [
		"player_1_is_on_floor",
		"player_1_is_dashing",
		"player_1_dash_available",
		"player_1_jump_input_blocked_until_release",
		"player_2_is_on_floor",
		"player_2_is_dashing",
		"player_2_dash_available",
		"player_2_jump_input_blocked_until_release",
		"balloon_sleeping",
		"balloon_waiting_for_first_touch",
		"balloon_player_contacts_armed",
		"accepting_gameplay_input",
		"round_has_valid_contact",
	]
	var integer_fields := [
		"schema_version",
		"physics_tick",
		"balloon_collision_mask",
		"player_1_score",
		"player_2_score",
		"player_1_sets",
		"player_2_sets",
		"round_number",
		"target_score",
		"sets_to_win",
	]
	var player_id_fields := [
		"controlled_player_id",
		"expected_balloon_player_id",
		"round_server_id",
		"next_server_id",
		"last_valid_toucher_id",
		"priority_player_id",
	]
	for field: String in AIObservation.SERIALIZED_FIELDS:
		if vector_fields.has(field):
			observation[field] = [0.0, 0.0]
		elif field == "arena_playable_bounds":
			observation[field] = [0.0, 0.0, 320.0, 180.0]
		elif boolean_fields.has(field):
			observation[field] = field == "accepting_gameplay_input"
		elif integer_fields.has(field):
			observation[field] = AIObservation.SCHEMA_VERSION if field == "schema_version" else 0
		elif player_id_fields.has(field):
			observation[field] = "player_1"
		elif field == "match_state":
			observation[field] = "active"
		elif field == "match_mode":
			observation[field] = "offline_episode"
		elif field == "player_1_movement_state" or field == "player_2_movement_state":
			observation[field] = "normal"
		elif field == "arena_id":
			observation[field] = cell["arena_id"]
		else:
			observation[field] = 0.0
	observation["round_number"] = 1
	observation["target_score"] = cell["target_score"]
	observation["sets_to_win"] = cell["sets_to_win"]
	return observation
