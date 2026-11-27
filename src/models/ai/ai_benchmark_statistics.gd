class_name AIBenchmarkStatistics
extends RefCounted

const CONFIDENCE_Z := 1.96


static func build_report(
	plan: Dictionary,
	results: Array[Dictionary],
	engine_version: String
) -> Dictionary:
	if not AIBenchmarkProtocol.validate_plan(plan):
		return _invalid("Benchmark plan failed validation.")
	if results.size() != plan["cells"].size():
		return _invalid("Benchmark result count does not match the planned matrix.")
	var expected_cells: Dictionary = {}
	for cell: Dictionary in plan["cells"]:
		expected_cells[AIBenchmarkProtocol.cell_key(cell)] = cell
	var results_by_key: Dictionary = {}
	for result: Dictionary in results:
		var key := AIBenchmarkProtocol.cell_key(result)
		if (
			not expected_cells.has(key)
			or results_by_key.has(key)
			or not _validate_result(result, expected_cells[key], plan["split"])
		):
			return _invalid("Benchmark results contain an invalid, duplicate, or unexpected cell.")
		results_by_key[key] = result.duplicate(true)

	var cell_groups: Dictionary = {}
	var valid_results: Array[Dictionary] = []
	var normalized_results: Array[Dictionary] = []
	var counts := {"complete": 0, "incomplete": 0, "discarded": 0}
	var initial_conditions_by_seed_arena: Dictionary = {}
	for cell: Dictionary in plan["cells"]:
		var key := AIBenchmarkProtocol.cell_key(cell)
		var result: Dictionary = results_by_key[key]
		if result["status"] == "complete":
			var initial_condition: Dictionary = result["initial_observation"].duplicate(true)
			initial_condition.erase("physics_tick")
			var condition_key := "%s|%d" % [cell["arena_id"], cell["seed"]]
			if not initial_conditions_by_seed_arena.has(condition_key):
				initial_conditions_by_seed_arena[condition_key] = initial_condition
			elif initial_conditions_by_seed_arena[condition_key] != initial_condition:
				result["status"] = "discarded"
				result["reason"] = "initial_conditions_mismatch"
		normalized_results.append(result)
		var group_key := _group_key(
			String(cell["arena_id"]),
			String(cell["player_1_profile"]),
			String(cell["player_2_profile"])
		)
		if not cell_groups.has(group_key):
			cell_groups[group_key] = _new_cell_group(cell, int(plan["seeds_per_cell"]))
		var group: Dictionary = cell_groups[group_key]
		if result["status"] == "complete":
			_accumulate_cell(group, result)
			valid_results.append(result)
			counts["complete"] += 1
		else:
			group[result["status"]] += 1
			counts[result["status"]] += 1

	var cell_reports: Array[Dictionary] = []
	for group: Dictionary in cell_groups.values():
		cell_reports.append(_finish_cell_group(group, bool(plan["smoke_only"])))
	cell_reports.sort_custom(_sort_cell_reports)

	var profile_reports := _aggregate_profiles(valid_results)
	var self_play_reports := _aggregate_self_play(valid_results)
	var head_to_head := _aggregate_head_to_head(plan, results_by_key)
	var overall_status := _overall_status(
		bool(plan["smoke_only"]),
		cell_reports,
		head_to_head
	)
	return {
		"schema_version": AIBenchmarkProtocol.SCHEMA_VERSION,
		"seed_manifest_version": plan["seed_manifest_version"],
		"split": plan["split"],
		"godot_version": engine_version,
		"seeds": plan["seeds"].duplicate(),
		"seeds_per_cell": plan["seeds_per_cell"],
		"arena_ids": plan["arena_ids"].duplicate(),
		"profile_order": plan["profile_order"].duplicate(),
		"target_score": plan["target_score"],
		"sets_to_win": plan["sets_to_win"],
		"smoke_only": plan["smoke_only"],
		"planned_matches": plan["cells"].size(),
		"result_counts": counts,
		"assessment": overall_status,
		"by_ordered_cell": cell_reports,
		"head_to_head": head_to_head,
		"by_profile": profile_reports,
		"self_play": self_play_reports,
		"episodes": normalized_results.duplicate(true),
	}


static func _validate_result(result: Dictionary, cell: Dictionary, split: String) -> bool:
	if (
		int(result.get("schema_version", -1)) != AIBenchmarkMatchObserver.SCHEMA_VERSION
		or result.get("split") != split
		or int(result.get("seed", -1)) != int(cell["seed"])
		or result.get("arena_id") != cell["arena_id"]
		or result.get("player_1_profile") != cell["player_1_profile"]
		or result.get("player_2_profile") != cell["player_2_profile"]
		or int(result.get("target_score", -1)) != int(cell["target_score"])
		or int(result.get("sets_to_win", -1)) != int(cell["sets_to_win"])
		or not ["complete", "incomplete", "discarded"].has(result.get("status"))
	):
		return false
	if result["status"] == "complete":
		return AIBenchmarkMatchObserver.validate_summary(result)
	return (
		typeof(result.get("reason")) == TYPE_STRING
		and not String(result.get("reason")).is_empty()
		and String(result["reason"]).length() <= 128
	)


static func _new_cell_group(cell: Dictionary, planned: int) -> Dictionary:
	return {
		"arena_id": cell["arena_id"],
		"player_1_profile": cell["player_1_profile"],
		"player_2_profile": cell["player_2_profile"],
		"planned_matches": planned,
		"complete": 0,
		"incomplete": 0,
		"discarded": 0,
		"player_1_wins": 0,
		"player_2_wins": 0,
		"points_awarded": {
			"player_1": 0,
			"player_2": 0,
		},
		"sets_won": {
			"player_1": 0,
			"player_2": 0,
		},
		"faults_by_player": {
			"player_1": {},
			"player_2": {},
		},
		"downward_faults": {
			"player_1": 0,
			"player_2": 0,
		},
		"downward_penalties": {
			"player_1": 0,
			"player_2": 0,
		},
		"opening_servers": {
			"player_1": 0,
			"player_2": 0,
		},
		"duration_ticks_total": 0,
		"seed_results": [],
		"seed_metrics": [],
	}


static func _accumulate_cell(group: Dictionary, result: Dictionary) -> void:
	group["complete"] += 1
	group["duration_ticks_total"] += int(result["duration_ticks"])
	var winner_id: String = result["match_winner_id"]
	var winner_seat := "player_1" if winner_id == "player_1" else "player_2"
	group["%s_wins" % winner_seat] += 1
	group["opening_servers"][result["opening_server_id"]] += 1
	var seed_metrics := {
		"player_1_win_score": 1.0 if winner_id == "player_1" else 0.0,
		"player_1_points_awarded": 0,
		"player_2_points_awarded": 0,
		"player_1_sets_won": 0,
		"player_2_sets_won": 0,
		"player_1_faults": 0,
		"player_2_faults": 0,
		"player_1_total_faults": 0,
		"player_2_total_faults": 0,
		"player_1_downward_faults": 0,
		"player_2_downward_faults": 0,
		"player_1_downward_penalties": 0,
		"player_2_downward_penalties": 0,
		"duration_ticks": int(result["duration_ticks"]),
	}
	for event: Dictionary in result["events"]:
		match event["type"]:
			"point_awarded":
				var winner: String = event["point_winner_id"]
				group["points_awarded"][winner] += 1
				seed_metrics["%s_points_awarded" % winner] += 1
				var reason: String = event["round_end_reason"]
				var faulting_player: String = event["faulting_player_id"]
				if not faulting_player.is_empty() and [
					"out_of_turn_contact",
					"spikes",
				].has(reason):
					var faults: Dictionary = group["faults_by_player"][faulting_player]
					faults[reason] = int(faults.get(reason, 0)) + 1
					seed_metrics["%s_faults" % faulting_player] += 1
					seed_metrics["%s_total_faults" % faulting_player] += 1
			"downward_fault":
				var faulting: String = event["faulting_player_id"]
				group["downward_faults"][faulting] += 1
				seed_metrics["%s_downward_faults" % faulting] += 1
				seed_metrics["%s_total_faults" % faulting] += 1
				if event["point_deducted"]:
					group["downward_penalties"][faulting] += 1
					seed_metrics["%s_downward_penalties" % faulting] += 1
			"set_won":
				var set_winner: String = event["set_winner_id"]
				group["sets_won"][set_winner] += 1
				seed_metrics["%s_sets_won" % set_winner] += 1
	group["seed_metrics"].append(seed_metrics)
	group["seed_results"].append({
		"seed": result["seed"],
		"winner_id": winner_id,
		"opening_server_id": result["opening_server_id"],
	})


static func _finish_cell_group(group: Dictionary, smoke_only: bool) -> Dictionary:
	var matches := int(group["complete"])
	var wins := int(group["player_1_wins"])
	var win_rate := float(wins) / matches if matches > 0 else 0.0
	var server_counts: Dictionary = group["opening_servers"]
	var server_total := int(server_counts["player_1"]) + int(server_counts["player_2"])
	var minority_share := (
		float(mini(int(server_counts["player_1"]), int(server_counts["player_2"])))
		/ server_total
		if server_total > 0
		else 0.0
	)
	var classification := _sample_classification(
		smoke_only,
		matches,
		int(group["incomplete"]),
		int(group["discarded"]),
		minority_share
	)
	var points_awarded: Dictionary = group["points_awarded"]
	var sets_won: Dictionary = group["sets_won"]
	var points_p1 := int(points_awarded["player_1"])
	var points_p2 := int(points_awarded["player_2"])
	return {
		"arena_id": group["arena_id"],
		"player_1_profile": group["player_1_profile"],
		"player_2_profile": group["player_2_profile"],
		"planned_matches": group["planned_matches"],
		"valid_matches": matches,
		"incomplete_matches": group["incomplete"],
		"discarded_matches": group["discarded"],
		"player_1_wins": wins,
		"player_2_wins": group["player_2_wins"],
		"player_1_win_rate": win_rate,
		"player_1_win_rate_wilson_95": wilson_interval(wins, matches),
		"points_awarded": points_awarded.duplicate(true),
		"points_conceded": {
			"player_1": points_p2,
			"player_2": points_p1,
		},
		"sets_won": sets_won.duplicate(true),
		"sets_lost": {
			"player_1": sets_won["player_2"],
			"player_2": sets_won["player_1"],
		},
		"faults_by_player": group["faults_by_player"].duplicate(true),
		"downward_faults": group["downward_faults"].duplicate(true),
		"downward_penalties": group["downward_penalties"].duplicate(true),
		"opening_server_counts": server_counts.duplicate(true),
		"opening_server_minority_share": minority_share,
		"mean_duration_ticks": (
			float(group["duration_ticks_total"]) / matches if matches > 0 else 0.0
		),
		"per_match_average": {
			"points_awarded": {
				"player_1": float(points_p1) / matches if matches > 0 else 0.0,
				"player_2": float(points_p2) / matches if matches > 0 else 0.0,
			},
			"sets_won": {
				"player_1": float(sets_won["player_1"]) / matches if matches > 0 else 0.0,
				"player_2": float(sets_won["player_2"]) / matches if matches > 0 else 0.0,
			},
			"faults": {
				"player_1": (
					float(_total_faults(group, "player_1")) / matches if matches > 0 else 0.0
				),
				"player_2": (
					float(_total_faults(group, "player_2")) / matches if matches > 0 else 0.0
				),
			},
			"downward_faults": {
				"player_1": float(group["downward_faults"]["player_1"]) / matches if matches > 0 else 0.0,
				"player_2": float(group["downward_faults"]["player_2"]) / matches if matches > 0 else 0.0,
			},
			"downward_penalties": {
				"player_1": float(group["downward_penalties"]["player_1"]) / matches if matches > 0 else 0.0,
				"player_2": float(group["downward_penalties"]["player_2"]) / matches if matches > 0 else 0.0,
			},
			"duration_ticks": (
				float(group["duration_ticks_total"]) / matches if matches > 0 else 0.0
			),
		},
		"seed_level_mean_stddev": _summarize_seed_metrics(group["seed_metrics"]),
		"seed_results": group["seed_results"].duplicate(true),
		"classification": classification,
	}


static func _aggregate_profiles(results: Array[Dictionary]) -> Array[Dictionary]:
	var aggregates: Dictionary = {}
	var per_seed_scores: Dictionary = {}
	for profile: String in AIBenchmarkProtocol.PROFILE_ORDER:
		aggregates[profile] = _empty_profile_aggregate(profile)
		per_seed_scores[profile] = {}
	for result: Dictionary in results:
		var p1_profile: String = result["player_1_profile"]
		var p2_profile: String = result["player_2_profile"]
		if p1_profile == p2_profile:
			continue
		_add_profile_result(
			aggregates[p1_profile],
			result,
			"player_1",
			per_seed_scores[p1_profile]
		)
		_add_profile_result(
			aggregates[p2_profile],
			result,
			"player_2",
			per_seed_scores[p2_profile]
		)
	var reports: Array[Dictionary] = []
	for profile: String in AIBenchmarkProtocol.PROFILE_ORDER:
		var aggregate: Dictionary = aggregates[profile]
		var matches := int(aggregate["matches"])
		aggregate["win_rate"] = (
			float(aggregate["wins"]) / matches if matches > 0 else 0.0
		)
		aggregate["win_rate_wilson_95"] = wilson_interval(
			int(aggregate["wins"]),
			matches
		)
		aggregate["seed_score_mean"] = _seed_score_mean(per_seed_scores[profile])
		aggregate["seed_score_stddev"] = _seed_score_stddev(per_seed_scores[profile])
		aggregate["mean_duration_ticks"] = (
			float(aggregate["duration_ticks_total"]) / matches if matches > 0 else 0.0
		)
		aggregate["per_match_average"] = {
			"points_awarded": (
				float(aggregate["points_awarded"]) / matches if matches > 0 else 0.0
			),
			"points_conceded": (
				float(aggregate["points_conceded"]) / matches if matches > 0 else 0.0
			),
			"sets_won": float(aggregate["sets_won"]) / matches if matches > 0 else 0.0,
			"sets_lost": float(aggregate["sets_lost"]) / matches if matches > 0 else 0.0,
			"downward_faults": (
				float(aggregate["downward_faults"]) / matches if matches > 0 else 0.0
			),
			"downward_penalties": (
				float(aggregate["downward_penalties"]) / matches if matches > 0 else 0.0
			),
			"faults": (
				float(_profile_fault_total(aggregate)) / matches if matches > 0 else 0.0
			),
		}
		for side_id: String in ["player_1", "player_2"]:
			var side_metrics: Dictionary = aggregate["by_side"][side_id]
			var side_matches := int(side_metrics["matches"])
			var side_wins := int(side_metrics["wins"])
			side_metrics["win_rate"] = (
				float(side_wins) / side_matches if side_matches > 0 else 0.0
			)
			side_metrics["win_rate_wilson_95"] = wilson_interval(
				side_wins,
				side_matches
			)
		reports.append(aggregate)
	return reports


static func _empty_profile_aggregate(profile: String) -> Dictionary:
	return {
		"profile": profile,
		"matches": 0,
		"wins": 0,
		"losses": 0,
		"win_rate": 0.0,
		"win_rate_wilson_95": _empty_interval(),
		"points_awarded": 0,
		"points_conceded": 0,
		"sets_won": 0,
		"sets_lost": 0,
		"faults_by_reason": {},
		"downward_faults": 0,
		"downward_penalties": 0,
		"duration_ticks_total": 0,
		"per_match_average": {},
		"actions": _empty_action_counts(),
		"by_side": {
			"player_1": {"matches": 0, "wins": 0},
			"player_2": {"matches": 0, "wins": 0},
		},
	}


static func _add_profile_result(
	aggregate: Dictionary,
	result: Dictionary,
	player_id: String,
	seed_scores: Dictionary
) -> void:
	var winner_id: String = result["match_winner_id"]
	var won := winner_id == player_id
	aggregate["matches"] += 1
	aggregate["wins"] += 1 if won else 0
	aggregate["losses"] += 0 if won else 1
	aggregate["duration_ticks_total"] += int(result["duration_ticks"])
	var side_metrics: Dictionary = aggregate["by_side"][player_id]
	side_metrics["matches"] += 1
	side_metrics["wins"] += 1 if won else 0
	for event: Dictionary in result["events"]:
		match event["type"]:
			"point_awarded":
				if event["point_winner_id"] == player_id:
					aggregate["points_awarded"] += 1
				else:
					aggregate["points_conceded"] += 1
				var faulting_player: String = event["faulting_player_id"]
				var reason: String = event["round_end_reason"]
				if faulting_player == player_id and [
					"out_of_turn_contact",
					"spikes",
				].has(reason):
					var faults: Dictionary = aggregate["faults_by_reason"]
					faults[reason] = int(faults.get(reason, 0)) + 1
			"downward_fault":
				if event["faulting_player_id"] == player_id:
					aggregate["downward_faults"] += 1
					if event["point_deducted"]:
						aggregate["downward_penalties"] += 1
			"set_won":
				if event["set_winner_id"] == player_id:
					aggregate["sets_won"] += 1
				else:
					aggregate["sets_lost"] += 1
	var actions: Dictionary = result["action_counts_by_player"][player_id]
	_accumulate_action_counts(aggregate["actions"], actions)
	var seed := int(result["seed"])
	var seed_entry: Dictionary = seed_scores.get(seed, {"score": 0.0, "matches": 0})
	seed_entry["score"] += 1.0 if won else 0.0
	seed_entry["matches"] += 1
	seed_scores[seed] = seed_entry


static func _aggregate_self_play(results: Array[Dictionary]) -> Array[Dictionary]:
	var aggregates: Dictionary = {}
	for profile: String in AIBenchmarkProtocol.PROFILE_ORDER:
		aggregates[profile] = {
			"profile": profile,
			"matches": 0,
			"player_1_wins": 0,
			"player_2_wins": 0,
			"opening_server_counts": {"player_1": 0, "player_2": 0},
		}
	var reports: Array[Dictionary] = []
	for result: Dictionary in results:
		var profile: String = result["player_1_profile"]
		if profile != result["player_2_profile"]:
			continue
		var aggregate: Dictionary = aggregates[profile]
		aggregate["matches"] += 1
		aggregate["%s_wins" % result["match_winner_id"]] += 1
		aggregate["opening_server_counts"][result["opening_server_id"]] += 1
	for aggregate: Dictionary in aggregates.values():
		var matches := int(aggregate["matches"])
		var wins := int(aggregate["player_1_wins"])
		aggregate["player_1_win_rate"] = (
			float(wins) / matches if matches > 0 else 0.0
		)
		aggregate["player_1_win_rate_wilson_95"] = wilson_interval(wins, matches)
		reports.append(aggregate)
	return reports


static func _aggregate_head_to_head(
	plan: Dictionary,
	results_by_key: Dictionary
) -> Array[Dictionary]:
	var reports: Array[Dictionary] = []
	var profiles: Array[String] = []
	for profile: String in AIBenchmarkProtocol.PROFILE_ORDER:
		profiles.append(profile)
	profiles.sort()
	for arena_id: String in plan["arena_ids"]:
		for first_index in range(profiles.size()):
			for second_index in range(first_index + 1, profiles.size()):
				var profile_a: String = profiles[first_index]
				var profile_b: String = profiles[second_index]
				var paired_scores: Array[float] = []
				var profile_a_wins := 0
				var profile_b_wins := 0
				var seeds_missing := 0
				var server_counts := {"player_1": 0, "player_2": 0}
				for seed: int in plan["seeds"]:
					var a_as_p1_key := AIBenchmarkProtocol.cell_key({
						"arena_id": arena_id,
						"player_1_profile": profile_a,
						"player_2_profile": profile_b,
						"seed": seed,
					})
					var b_as_p1_key := AIBenchmarkProtocol.cell_key({
						"arena_id": arena_id,
						"player_1_profile": profile_b,
						"player_2_profile": profile_a,
						"seed": seed,
					})
					var first: Dictionary = results_by_key[a_as_p1_key]
					var second: Dictionary = results_by_key[b_as_p1_key]
					if first["status"] != "complete" or second["status"] != "complete":
						seeds_missing += 1
						continue
					if first["opening_server_id"] != second["opening_server_id"]:
						seeds_missing += 1
						continue
					server_counts[first["opening_server_id"]] += 1
					var a_score_p1 := 1.0 if first["match_winner_id"] == "player_1" else 0.0
					var a_score_p2 := 1.0 if second["match_winner_id"] == "player_2" else 0.0
					profile_a_wins += int(a_score_p1) + int(a_score_p2)
					profile_b_wins += 2 - int(a_score_p1) - int(a_score_p2)
					paired_scores.append((a_score_p1 + a_score_p2) * 0.5)
				reports.append(_finish_head_to_head(
					arena_id,
					profile_a,
					profile_b,
					paired_scores,
					profile_a_wins,
					profile_b_wins,
					seeds_missing,
					server_counts,
					bool(plan["smoke_only"])
				))
	return reports


static func _finish_head_to_head(
	arena_id: String,
	profile_a: String,
	profile_b: String,
	paired_scores: Array[float],
	profile_a_wins: int,
	profile_b_wins: int,
	seeds_missing: int,
	server_counts: Dictionary,
	smoke_only: bool
) -> Dictionary:
	var blocks := paired_scores.size()
	var mean_score := _mean(paired_scores)
	var differences: Array[float] = []
	for score: float in paired_scores:
		differences.append(2.0 * score - 1.0)
	var difference := mean_score * 2.0 - 1.0
	var interval := _mean_interval(differences)
	var server_total := int(server_counts["player_1"]) + int(server_counts["player_2"])
	var minority_share := (
		float(mini(int(server_counts["player_1"]), int(server_counts["player_2"])))
		/ server_total
		if server_total > 0
		else 0.0
	)
	var classification := _sample_classification(
		smoke_only,
		blocks,
		seeds_missing,
		0,
		minority_share
	)
	return {
		"arena_id": arena_id,
		"profile_a": profile_a,
		"profile_b": profile_b,
		"paired_seed_blocks": blocks,
		"valid_matches": blocks * 2,
		"missing_or_mismatched_blocks": seeds_missing,
		"profile_a_mean_match_score": mean_score,
		"profile_a_wins": profile_a_wins,
		"profile_b_wins": profile_b_wins,
		"profile_a_win_rate_wilson_95": wilson_interval(
			profile_a_wins,
			profile_a_wins + profile_b_wins
		),
		"profile_a_win_score_difference": difference,
		"profile_a_win_score_difference_95": interval,
		"opening_server_counts": server_counts.duplicate(true),
		"opening_server_minority_share": minority_share,
		"classification": classification,
	}


static func _sample_classification(
	smoke_only: bool,
	complete_blocks: int,
	incomplete: int,
	discarded: int,
	opening_server_minority_share: float
) -> String:
	if smoke_only:
		return "smoke_only"
	if complete_blocks < AIBenchmarkProtocol.MIN_COMPLETE_SEED_BLOCKS:
		return "inconclusive_insufficient_seed_blocks"
	if incomplete > 0 or discarded > 0:
		return "inconclusive_incomplete_or_discarded_records"
	if opening_server_minority_share < AIBenchmarkProtocol.MIN_OPENING_SERVER_SHARE:
		return "inconclusive_opening_server_imbalance"
	return "descriptive_only"


static func _overall_status(
	smoke_only: bool,
	cells: Array[Dictionary],
	head_to_head: Array[Dictionary]
) -> String:
	if smoke_only:
		return "smoke_only"
	for report: Dictionary in cells:
		if report["classification"] != "descriptive_only":
			return "inconclusive"
	for report: Dictionary in head_to_head:
		if report["classification"] != "descriptive_only":
			return "inconclusive"
	return "descriptive_only_exploratory_no_superiority_claim"


static func _accumulate_action_counts(target: Dictionary, source: Dictionary) -> void:
	for intent: String in source["intents"]:
		var target_intents: Dictionary = target["intents"]
		target_intents[intent] = int(target_intents.get(intent, 0)) + int(source["intents"][intent])
	for count_key: String in [
		"jump_press_commands",
		"jump_hold_commands",
		"dash_press_commands",
	]:
		target[count_key] += int(source[count_key])


static func _empty_action_counts() -> Dictionary:
	return {
		"intents": {},
		"jump_press_commands": 0,
		"jump_hold_commands": 0,
		"dash_press_commands": 0,
	}


static func _seed_score_mean(seed_scores: Dictionary) -> float:
	var scores: Array[float] = []
	for entry: Dictionary in seed_scores.values():
		if int(entry["matches"]) > 0:
			scores.append(float(entry["score"]) / int(entry["matches"]))
	return _mean(scores)


static func _seed_score_stddev(seed_scores: Dictionary) -> float:
	var scores: Array[float] = []
	for entry: Dictionary in seed_scores.values():
		if int(entry["matches"]) > 0:
			scores.append(float(entry["score"]) / int(entry["matches"]))
	return _sample_stddev(scores)


static func _summarize_seed_metrics(seed_metrics: Array) -> Dictionary:
	var metric_names := [
		"player_1_win_score",
		"player_1_points_awarded",
		"player_2_points_awarded",
		"player_1_sets_won",
		"player_2_sets_won",
		"player_1_faults",
		"player_2_faults",
		"player_1_total_faults",
		"player_2_total_faults",
		"player_1_downward_faults",
		"player_2_downward_faults",
		"player_1_downward_penalties",
		"player_2_downward_penalties",
		"duration_ticks",
	]
	var result: Dictionary = {}
	for metric_name: String in metric_names:
		var values: Array[float] = []
		for seed_entry: Variant in seed_metrics:
			if typeof(seed_entry) != TYPE_DICTIONARY:
				continue
			values.append(float(seed_entry[metric_name]))
		result[metric_name] = {
			"samples": values.size(),
			"mean": _mean(values),
			"sample_stddev": _sample_stddev(values),
		}
	return result


static func _total_faults(group: Dictionary, player_id: String) -> int:
	var total := int(group["downward_faults"][player_id])
	var reasons: Dictionary = group["faults_by_player"][player_id]
	for count: int in reasons.values():
		total += count
	return total


static func _profile_fault_total(aggregate: Dictionary) -> int:
	var total := int(aggregate["downward_faults"])
	for count: int in aggregate["faults_by_reason"].values():
		total += count
	return total


static func _group_key(arena_id: String, p1_profile: String, p2_profile: String) -> String:
	return "%s|%s|%s" % [arena_id, p1_profile, p2_profile]


static func _sort_cell_reports(a: Dictionary, b: Dictionary) -> bool:
	var a_key := _group_key(a["arena_id"], a["player_1_profile"], a["player_2_profile"])
	var b_key := _group_key(b["arena_id"], b["player_1_profile"], b["player_2_profile"])
	return a_key < b_key


static func wilson_interval(successes: int, trials: int) -> Dictionary:
	if trials <= 0 or successes < 0 or successes > trials:
		return _empty_interval()
	var n := float(trials)
	var p := float(successes) / n
	var z2 := CONFIDENCE_Z * CONFIDENCE_Z
	var denominator := 1.0 + z2 / n
	var center := (p + z2 / (2.0 * n)) / denominator
	var half_width := CONFIDENCE_Z * sqrt(
		(p * (1.0 - p) / n) + (z2 / (4.0 * n * n))
	) / denominator
	return {
		"lower": maxf(center - half_width, 0.0),
		"upper": minf(center + half_width, 1.0),
		"confidence": 0.95,
		"method": "wilson_score",
	}


static func _mean_interval(values: Array[float]) -> Dictionary:
	if values.size() < 2:
		return {"lower": null, "upper": null, "confidence": 0.95, "method": "unavailable"}
	var mean := _mean(values)
	var half_width := CONFIDENCE_Z * _sample_stddev(values) / sqrt(float(values.size()))
	return {
		"lower": maxf(mean - half_width, -1.0),
		"upper": minf(mean + half_width, 1.0),
		"confidence": 0.95,
		"method": "paired_seed_normal_approximation",
	}


static func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value: float in values:
		total += value
	return total / values.size()


static func _sample_stddev(values: Array[float]) -> float:
	if values.size() < 2:
		return 0.0
	var mean := _mean(values)
	var sum_squared := 0.0
	for value: float in values:
		sum_squared += (value - mean) * (value - mean)
	return sqrt(sum_squared / float(values.size() - 1))


static func _empty_interval() -> Dictionary:
	return {"lower": null, "upper": null, "confidence": 0.95, "method": "unavailable"}


static func _invalid(reason: String) -> Dictionary:
	push_error(reason)
	return {"ok": false, "error": reason}
