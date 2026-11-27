extends SceneTree

const ARENA_IDS := ["primary-flat", "hazard-arena", "classic", "sky-towers"]
const DEVELOPMENT_SEEDS := [4127, 8911]

var _failed: bool = false
var _outcomes: Dictionary = {"player_1": 0, "player_2": 0}


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _run() -> void:
	for arena_index in ARENA_IDS.size():
		for seed_index in DEVELOPMENT_SEEDS.size():
			var arena_id: String = ARENA_IDS[arena_index]
			var seed: int = DEVELOPMENT_SEEDS[seed_index]
			var result := await _play_seeded_match(arena_id, seed, (arena_index + seed_index) % 4)
			if result.is_empty():
				continue
			_outcomes[result] = int(_outcomes[result]) + 1
	_expect(_outcomes.player_1 > 0 and _outcomes.player_2 > 0, "Development seed matrix did not produce both authoritative match outcomes: %s" % _outcomes)
	print("Tactical CPU seed matrix outcomes: %s" % _outcomes)
	quit(1 if _failed else 0)


func _play_seeded_match(arena_id: String, seed: int, style_index: int) -> String:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	manager.target_score = 1
	manager.sets_to_win = 1
	manager.round_intermission = 0.02
	# The headless P1 has no keyboard input. Keep the seeded CPU as the opening server
	# so every run exercises an actual match instead of waiting for a human serve.
	manager.coin_toss_override = 1
	root.add_child(main_scene)
	await process_frame
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level(arena_id)
	var ai_controller: AIController = arena.get_node("AIController")
	ai_controller.configuration.play_style = style_index as AIConfiguration.PlayStyle
	manager.restart_match_with_seed(seed)
	var player_2: PlayerController = arena.get_node("Player2")
	var observed_cpu_motion := false
	var observed_authoritative_contact := false
	for _frame in range(1800):
		if manager.match_state == MatchManager.MatchState.COMPLETE:
			break
		await physics_frame
		observed_cpu_motion = observed_cpu_motion or player_2.velocity.length_squared() > 16.0
		observed_authoritative_contact = observed_authoritative_contact or manager.round_has_valid_contact
	var player_1: PlayerController = arena.get_node("Player1")
	_expect(
		manager.match_state == MatchManager.MatchState.COMPLETE
		and manager.match_winner in [player_1, player_2]
		and ai_controller.decision_count > 0
		and observed_cpu_motion
		and observed_authoritative_contact,
		"Seeded tactical match failed to complete legally: arena=%s seed=%s state=%s reason=%s expected=%s p2=%s balloon=%s prediction=%s/%s decision=%s route=%s valid_contact=%s." % [
			arena_id,
			seed,
			manager.match_state,
			manager.round_end_reason,
			manager.expected_balloon_player.name if manager.expected_balloon_player != null else "none",
			arena.get_node("Player2").global_position,
			arena.get_node("Balloon").global_position,
			ai_controller.last_prediction.status if ai_controller.last_prediction != null else -1,
			ai_controller.last_prediction.positions.size() if ai_controller.last_prediction != null else 0,
			ai_controller.last_decision.selected_action.intent_id if ai_controller.last_decision != null else "none",
			ai_controller.last_navigation_route,
			manager.round_has_valid_contact,
		]
	)
	if manager.match_state != MatchManager.MatchState.COMPLETE:
		main_scene.queue_free()
		await process_frame
		return ""
	var outcome := "player_1" if manager.match_winner == player_1 else "player_2"
	print("arena=%s seed=%s style=%s winner=%s score=%s-%s sets=%s-%s" % [arena_id, seed, AIConfiguration.PlayStyle.keys()[style_index].to_lower(), outcome, manager.player_1_score, manager.player_2_score, manager.player_1_sets, manager.player_2_sets])
	main_scene.queue_free()
	await process_frame
	return outcome
