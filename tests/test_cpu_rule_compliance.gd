extends SceneTree

const TEST_CPU_BRAIN := preload("res://src/models/player/test_cpu_brain.gd")
const INTERCEPTION_PREDICTOR := preload("res://src/models/player/cpu_interception_predictor.gd")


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
	menu._select_player_count(1)
	menu._select_level("primary-flat")
	await process_frame
	var arena: Node = main_scene.get_node("Arena")
	var manager := arena.get_node("MatchManager") as MatchManager
	var player_1 := arena.get_node("Player1") as PlayerController
	var player_2 := arena.get_node("Player2") as PlayerController
	var balloon := arena.get_node("Balloon") as BalloonController
	var level_manager := arena.get_node("LevelManager") as LevelManager
	for _frame in range(3):
		await physics_frame
	manager.round_intermission = 0.02
	manager.match_state = MatchManager.MatchState.ACTIVE
	manager.accepting_gameplay_input = true
	var cpu := TEST_CPU_BRAIN.new(player_2, level_manager.active_nav_graph) as TestCPUBrain
	player_2.cpu_controller.set_brain(cpu)
	player_2.bot_enabled = true
	player_2.global_position = Vector2(160.0, 134.0)
	player_2.velocity = Vector2.ZERO
	balloon.freeze = false
	balloon.waiting_for_first_touch = false
	balloon.gravity_scale = 0.0
	balloon.global_position = Vector2(160.0, 150.0)
	balloon.linear_velocity = Vector2.ZERO
	balloon.player_contacts_armed = true
	balloon.setup_overlap_player_ids.clear()
	balloon.player_contact_cooldowns.clear()

	manager.expected_balloon_player = player_1
	manager.pending_normal_hits.clear()
	manager.pending_dash_rescues.clear()
	manager.pending_expected_player = null
	cpu.decide(1.0 / 60.0)
	if not _expect(
		player_2.cpu_balloon_contact_suppressed,
		"CPU did not suppress balloon contact outside its turn."
	):
		return
	balloon._on_player_contact_area_body_entered(player_2)
	var dash_rescue_accepted := balloon.apply_dash_rescue(player_2, Vector2.UP)
	if not _expect(
		manager.pending_normal_hits.is_empty()
		and not dash_rescue_accepted,
		"Out-of-turn CPU contact was registered through normal or dash input."
	):
		return

	manager.expected_balloon_player = player_2
	player_2.cpu_balloon_contact_suppressed = false
	cpu.decide(1.0 / 60.0)
	var downward_contact := balloon.predict_normal_contact_result(player_2)
	if not _expect(
		downward_contact["resulting_velocity"].y > 0.0
		and player_2.cpu_balloon_contact_suppressed,
		"CPU did not suppress a contact whose launch would send the balloon downward."
	):
		return
	balloon.global_position = Vector2(40.0, 150.0)
	balloon.linear_velocity = downward_contact["resulting_velocity"]
	var saved_collision_mask := balloon.collision_mask
	balloon.collision_mask = 0
	var short_fall_trace := INTERCEPTION_PREDICTOR.trace(
		balloon,
		level_manager.active_arena.playable_bounds,
		balloon.downward_warning_duration
	)
	balloon.collision_mask = saved_collision_mask
	if not _expect(
		short_fall_trace.size() > 1
		and float(short_fall_trace.size() - 1) / 60.0 < balloon.downward_warning_duration
		and short_fall_trace[-1].y > short_fall_trace[0].y,
		"Rule test did not produce a downward trajectory reaching the scoring floor within the warning window."
	):
		return
	balloon.global_position = Vector2(160.0, 150.0)
	balloon.linear_velocity = Vector2.ZERO
	balloon._on_player_contact_area_body_entered(player_2)
	if not _expect(
		manager.pending_normal_hits.is_empty(),
		"CPU's suppressed downward contact was queued as a valid hit."
	):
		return

	player_2.bot_enabled = false
	player_2.cpu_balloon_contact_suppressed = false
	manager.player_2_score = 1
	var fault_events: Array[Dictionary] = []
	manager.downward_fault_replayed.connect(
		func(faulting_player: CharacterBody2D, point_deducted: bool) -> void:
			fault_events.append(
				{"player": faulting_player, "point_deducted": point_deducted}
			)
	)
	if not await _trigger_downward_fault(manager, balloon, player_2):
		return
	if not _expect(
		fault_events.size() == 1
		and fault_events[0]["player"] == player_2
		and not fault_events[0]["point_deducted"]
		and manager.player_2_score == 1
		and manager.round_end_reason == "downward_hit",
		"First downward fault did not replay without a point deduction."
	):
		return
	if not await _wait_for_active_match(manager):
		return
	if not _expect(
		manager.consecutive_downward_fault_player == player_2
		and manager.consecutive_downward_fault_count == 1,
		"Replay setup cleared the first same-player downward fault."
	):
		return

	if not await _trigger_downward_fault(manager, balloon, player_2):
		return
	if not _expect(
		fault_events.size() == 2
		and fault_events[1]["point_deducted"]
		and manager.player_2_score == 0
		and manager.next_server == player_1
		and manager.round_end_reason == "downward_hit",
		"Second consecutive downward fault did not deduct one point and replay for the opponent."
	):
		return
	if not await _wait_for_active_match(manager):
		return

	manager.player_2_score = 0
	if not await _trigger_downward_fault(manager, balloon, player_2):
		return
	if not await _wait_for_active_match(manager):
		return
	if not await _trigger_downward_fault(manager, balloon, player_2):
		return
	if not _expect(
		fault_events.size() == 4
		and fault_events[3]["point_deducted"]
		and manager.player_2_score == 0,
		"Repeat-fault deduction reduced a zero score below zero."
	):
		return
	if not await _wait_for_active_match(manager):
		return

	manager.consecutive_downward_fault_player = player_2
	manager.consecutive_downward_fault_count = 1
	manager.round_has_valid_contact = true
	manager.last_valid_toucher = player_1
	manager.downward_warning_player = null
	balloon.clear_downward_warning()
	manager._on_ground_touched()
	await process_frame
	if not _expect(
		manager.consecutive_downward_fault_count == 0
		and manager.consecutive_downward_fault_player == null,
		"An ordinary completed point did not clear the downward-fault streak."
	):
		return
	if not await _wait_for_active_match(manager):
		return

	manager.consecutive_downward_fault_player = player_2
	manager.consecutive_downward_fault_count = 1
	manager.match_state = MatchManager.MatchState.ACTIVE
	manager._resolve_fault(player_2)
	if not _expect(
		manager.consecutive_downward_fault_count == 0
		and manager.consecutive_downward_fault_player == null,
		"A different fault type did not clear the downward-fault streak."
	):
		return
	if not await _wait_for_active_match(manager):
		return

	manager.consecutive_downward_fault_player = player_2
	manager.consecutive_downward_fault_count = 1
	manager.restart_match()
	if not await _wait_for_active_match(manager):
		return
	if not _expect(
		manager.consecutive_downward_fault_count == 0
		and manager.consecutive_downward_fault_player == null,
		"A new match did not clear the downward-fault streak."
	):
		return
	main_scene.queue_free()
	await process_frame
	print("CPU turn safety, downward-fault replay streak, deduction, and reset cases verified.")
	quit()


func _trigger_downward_fault(
	manager: MatchManager,
	balloon: BalloonController,
	faulting_player: PlayerController
) -> bool:
	manager.match_state = MatchManager.MatchState.ACTIVE
	manager.accepting_gameplay_input = true
	manager.set_next_server(faulting_player)
	faulting_player.global_position = Vector2(160.0, 134.0)
	faulting_player.velocity = Vector2.ZERO
	balloon.reset_round(Vector2(160.0, 150.0))
	balloon.player_contact_area.monitoring = false
	balloon.waiting_for_first_touch = false
	balloon.gravity_scale = 0.0
	balloon.player_contacts_armed = true
	balloon.setup_overlap_player_ids.clear()
	balloon.player_contact_cooldowns.clear()
	balloon._on_player_contact_area_body_entered(faulting_player)
	manager.resolve_pending_contacts()
	if not _expect(
		balloon.is_downward_warning_active()
		and balloon.downward_warning_duration == 1.5
		and manager.pending_normal_hits.is_empty(),
		"Downward contact did not start the existing 1.5-second warning."
	):
		return false
	balloon.freeze = true
	balloon.linear_velocity = Vector2.ZERO
	await create_timer(0.1).timeout
	if not _expect(
		balloon.is_downward_warning_active(),
		"Downward warning expired before the 1.5-second confirmation window."
	):
		return false
	balloon.ground_touched.emit()
	return _expect(
		manager.match_state == MatchManager.MatchState.ROUND_OVER,
		"Scoring-floor contact inside the warning window did not resolve the fault."
	)


func _wait_for_active_match(manager: MatchManager) -> bool:
	for _frame in range(60):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			return true
		await physics_frame
	return _expect(false, "Downward-fault replay did not restore the active point.")
