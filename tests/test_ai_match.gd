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
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.coin_toss_override = 1
	manager.target_score = 1
	manager.sets_to_win = 1
	manager.round_intermission = 0.05
	root.add_child(main_scene)
	await process_frame

	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("primary-flat")
	for _frame in range(360):
		if manager.match_state == MatchManager.MatchState.COMPLETE:
			break
		await physics_frame

	var player_2: PlayerController = arena.get_node("Player2")
	var ai_controller: AIController = arena.get_node("AIController")
	if not _expect(
		manager.match_mode == MatchManager.MatchMode.HUMAN_VS_AI
		and ai_controller.decision_count > 0
		and manager.round_has_valid_contact
		and manager.last_valid_toucher == player_2
		and manager.match_state == MatchManager.MatchState.COMPLETE
		and manager.match_winner in [arena.get_node("Player1"), player_2]
		and not ai_controller.enabled
		and ai_controller.last_opponent_estimate.sample_count == 0,
		"Offline AI match failed: decisions=%s valid_contact=%s last_toucher=%s state=%s winner=%s enabled=%s." % [ai_controller.decision_count, manager.round_has_valid_contact, manager.last_valid_toucher, manager.match_state, manager.match_winner, ai_controller.enabled]
	):
		return

	print("Offline human-versus-AI match served and completed through authoritative gameplay; winner: %s." % manager.match_winner.name)
	main_scene.queue_free()
	await process_frame
	quit()
