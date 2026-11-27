extends SceneTree

const TrajectoryPredictor = preload("res://src/models/ai/ai_trajectory_predictor.gd")
const TrajectoryPrediction = preload("res://src/models/ai/ai_trajectory_prediction.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_local_match()
	menu._select_level("classic")

	var arena: Node = main_scene.get_node("Arena")
	var player_1: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	var balloon: BalloonController = arena.get_node("Balloon")
	var match_manager: MatchManager = arena.get_node("MatchManager")
	var level_manager: LevelManager = arena.get_node("LevelManager")
	for _frame in range(12):
		if match_manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if not _expect(
		match_manager.match_state == MatchManager.MatchState.ACTIVE,
		"Trajectory sampling requires an active match."
	):
		return

	var registered_arenas := level_manager.get_available_arenas()
	if not _expect(not registered_arenas.is_empty(), "No registered arenas are available to sample."):
		return
	var sample_count := 12
	var step_seconds := 1.0 / float(Engine.physics_ticks_per_second)
	for arena_data: ArenaData in registered_arenas:
		if not _expect(
			level_manager.select_arena(arena_data.id),
			"Could not activate registered arena '%s'." % arena_data.id
		):
			return
		await physics_frame
		var bounds := arena_data.playable_bounds
		player_1.reset_for_round(
			Vector2(bounds.position.x + bounds.size.x * 0.85, bounds.position.y + bounds.size.y * 0.82)
		)
		player_2.reset_for_round(
			Vector2(bounds.position.x + bounds.size.x * 0.9, bounds.position.y + bounds.size.y * 0.9)
		)
		balloon.reset_round(
			Vector2(bounds.position.x + bounds.size.x * 0.25, bounds.position.y + 28.0)
		)
		balloon.linear_velocity = Vector2(12.0, -5.0)
		balloon.sleeping = false
		await physics_frame

		var observation := AIObservation.capture(
			player_1,
			player_2,
			balloon,
			match_manager,
			arena_data
		)
		if not _expect(observation != null, "Could not capture trajectory state in '%s'." % arena_data.id):
			return
		var prediction: AITrajectoryPrediction = TrajectoryPredictor.predict(
			observation,
			balloon,
			step_seconds * sample_count,
			sample_count
		)
		if not _expect(
			prediction != null
			and prediction.status == TrajectoryPrediction.Status.COMPLETE
			and prediction.positions.size() == sample_count + 1
			and prediction.sample_times.size() == sample_count + 1,
			"Trajectory projection did not produce the bounded sample horizon in '%s' (status=%s, reason=%s)." % [
				arena_data.id,
				prediction.status if prediction != null else -1,
				prediction.stop_reason if prediction != null else "no prediction",
			]
		):
			return

		var predicted_positions := prediction.positions
		for sample_index in range(1, sample_count + 1):
			await physics_frame
			var error_distance := balloon.global_position.distance_to(
				predicted_positions[sample_index]
			)
			if not _expect(
				error_distance <= 2.0,
				"Trajectory diverged from engine motion in '%s' at sample %d by %.3f px." % [
					arena_data.id,
					sample_index,
					error_distance,
				]
			):
				return

		balloon.reset_round(
			Vector2(
				bounds.position.x + bounds.size.x * 0.1,
				bounds.end.y - 42.0
			)
		)
		balloon.linear_velocity = Vector2(0.0, 200.0)
		var floor_observation := AIObservation.capture(
			player_1,
			player_2,
			balloon,
			match_manager,
			arena_data
		)
		var floor_prediction: AITrajectoryPrediction = TrajectoryPredictor.predict(
			floor_observation,
			balloon,
			0.75
		)
		var floor_contact_labeled := (
			floor_prediction != null
			and floor_prediction.status == TrajectoryPrediction.Status.UNCERTAIN
			and (
				arena_data.id != "primary-flat"
				or floor_prediction.stop_reason.contains("scoring_ground")
			)
		)
		if not _expect(
			floor_contact_labeled,
			"Relevant surface contact was not labeled uncertain in '%s' (reason=%s)." % [
				arena_data.id,
				floor_prediction.stop_reason if floor_prediction != null else "no prediction",
			]
		):
			return

		if arena_data.id == "hazard-arena":
			var trampoline_layer: TileMapLayer
			for grouped_node: Node in get_nodes_in_group("trampoline"):
				if grouped_node is TileMapLayer:
					trampoline_layer = grouped_node as TileMapLayer
					break
			if not _expect(
				trampoline_layer != null and not trampoline_layer.get_used_cells().is_empty(),
				"Registered hazard arena does not expose its trampoline tiles."
			):
				return

			var trampoline_start := trampoline_layer.to_global(
				trampoline_layer.map_to_local(trampoline_layer.get_used_cells()[0])
			) + Vector2.UP * 24.0
			balloon.reset_round(trampoline_start)
			balloon.linear_velocity = Vector2(0.0, 220.0)
			var trampoline_observation := AIObservation.capture(
				player_1,
				player_2,
				balloon,
				match_manager,
				arena_data
			)
			var state_before_prediction := balloon.global_position
			var velocity_before_prediction := balloon.linear_velocity
			var score_before_prediction := match_manager.player_1_score
			var trampoline_prediction: AITrajectoryPrediction = TrajectoryPredictor.predict(
				trampoline_observation,
				balloon,
				0.75
			)
			var highest_projected_y := trampoline_start.y
			if trampoline_prediction != null:
				for projected_position: Vector2 in trampoline_prediction.positions:
					highest_projected_y = maxf(highest_projected_y, projected_position.y)
			if not _expect(
				trampoline_prediction != null
				and trampoline_prediction.status == TrajectoryPrediction.Status.UNCERTAIN
				and trampoline_prediction.stop_reason == "trampoline_bounce_estimate"
				and trampoline_prediction.positions.size() > 10
				and trampoline_prediction.positions[-1].y < highest_projected_y - 10.0
				and balloon.global_position == state_before_prediction
				and balloon.linear_velocity == velocity_before_prediction
				and match_manager.player_1_score == score_before_prediction,
				"Trampoline prediction was not labeled or changed authoritative gameplay state."
			):
				return

			balloon.reset_round(trampoline_start)
			balloon.linear_velocity = Vector2(0.0, 220.0)
			var actual_trampoline_contact := false
			for _frame in range(24):
				await physics_frame
				if balloon.linear_velocity.y < 0.0:
					actual_trampoline_contact = true
					break
			if not _expect(
				actual_trampoline_contact,
				"Balloon did not receive the active trampoline's live bounce."
			):
				return
			var post_contact_observation := AIObservation.capture(
				player_1,
				player_2,
				balloon,
				match_manager,
				arena_data
			)
			var post_contact_prediction: AITrajectoryPrediction = TrajectoryPredictor.predict(
				post_contact_observation,
				balloon,
				0.2
			)
			if not _expect(
				post_contact_observation.balloon_velocity.y < 0.0
				and post_contact_prediction != null
				and post_contact_prediction.positions.size() > 1
				and post_contact_prediction.positions[1].y < post_contact_observation.balloon_position.y,
				"Fresh observation after trampoline contact did not produce an upward re-prediction."
			):
				return

	var fresh_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		match_manager,
		level_manager.get_selected_arena()
	)
	await physics_frame
	var stale_prediction: AITrajectoryPrediction = TrajectoryPredictor.predict(
		fresh_observation,
		balloon,
		0.2
	)
	if not _expect(
		stale_prediction != null
		and stale_prediction.status == TrajectoryPrediction.Status.UNCERTAIN
		and stale_prediction.stop_reason == "stale_observation",
		"Predictor accepted a snapshot from an earlier physics tick."
	):
		return

	balloon.reset_round(Vector2(160.0, 60.0), true)
	var waiting_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		match_manager,
		level_manager.get_selected_arena()
	)
	var bounded_prediction: AITrajectoryPrediction = TrajectoryPredictor.predict(
		waiting_observation,
		balloon,
		30.0
	)
	if not _expect(
		bounded_prediction != null
		and bounded_prediction.status == TrajectoryPrediction.Status.TRUNCATED
		and bounded_prediction.positions.size() == TrajectoryPredictor.MAX_STEPS + 1
		and bounded_prediction.stop_reason == "step_limit",
		"Trajectory horizon exceeded its fixed maximum step budget."
	):
		return

	print("Trajectory projection matched sampled physics in %d registered arenas." % registered_arenas.size())
	main_scene.queue_free()
	await process_frame
	quit()
