extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var baseline := await _play_match(false)
	if baseline.is_empty():
		return
	var monitored := await _play_match(true)
	if monitored.is_empty():
		return
	if not _expect(
		baseline == monitored,
		"Enabling best-effort telemetry changed the authoritative AI match result."
	):
		return
	print(
		"Dashboard-disabled and receiver-absent AI matches produced identical authoritative results: ",
		JSON.stringify(monitored)
	)
	quit()


func _play_match(telemetry_enabled: bool) -> Dictionary:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.coin_toss_override = 1
	manager.target_score = 1
	manager.sets_to_win = 1
	manager.round_intermission = 0.05
	var controller: AIController = arena.get_node("AIController")
	controller.dashboard_telemetry_enabled = telemetry_enabled
	root.add_child(main_scene)
	await process_frame

	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("primary-flat")
	for frame in range(360):
		if telemetry_enabled and frame == 60:
			controller.dashboard_telemetry_enabled = false
		elif telemetry_enabled and frame == 120:
			controller.dashboard_telemetry_enabled = true
		if manager.match_state == MatchManager.MatchState.COMPLETE:
			break
		await physics_frame

	if (
		manager.match_state != MatchManager.MatchState.COMPLETE
		or manager.match_winner == null
	):
		push_error("Dashboard isolation match did not finish authoritatively.")
		main_scene.queue_free()
		await process_frame
		quit(1)
		return {}

	var result := {
		"winner": (
			PlayerActionCatalog.PLAYER_ONE_PREFIX
			if manager.match_winner == arena.get_node("Player1")
			else PlayerActionCatalog.PLAYER_TWO_PREFIX
		),
		"player_1_score": manager.player_1_score,
		"player_2_score": manager.player_2_score,
		"player_1_sets": manager.player_1_sets,
		"player_2_sets": manager.player_2_sets,
	}
	main_scene.queue_free()
	await process_frame
	return result
