extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _wait_until_active(manager: MatchManager) -> bool:
	for _frame in range(12):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			return true
		await physics_frame
	return false


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame

	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	var ai_controller: AIController = arena.get_node("AIController")
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("primary-flat")
	if not await _wait_until_active(manager):
		_expect(false, "AI memory lifecycle match did not become active.")
		return
	for _frame in range(12):
		await physics_frame
	var samples_before_round := ai_controller.last_opponent_estimate.sample_count
	if not _expect(
		samples_before_round > 0,
		"AI controller did not collect active-match observations."
	):
		return

	manager._restart_point()
	if not await _wait_until_active(manager):
		_expect(false, "AI memory lifecycle next round did not become active.")
		return
	for _frame in range(6):
		await physics_frame
	if not _expect(
		ai_controller.last_opponent_estimate.sample_count > samples_before_round,
		"Opponent memory was not retained across the round boundary."
	):
		return

	manager.restart_match()
	if not _expect(
		ai_controller.last_opponent_estimate.sample_count == 0,
		"Starting a new match retained prior-match opponent memory."
	):
		return
	if not await _wait_until_active(manager):
		_expect(false, "Restarted AI memory lifecycle match did not become active.")
		return

	print("AI opponent memory resets per match, persists across rounds, and clears at match end.")
	main_scene.queue_free()
	await process_frame
	quit()
