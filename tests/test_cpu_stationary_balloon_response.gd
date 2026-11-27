extends SceneTree

const LOCAL_BRAIN := preload("res://src/models/player/local_brain.gd")
const TEST_CPU_BRAIN := preload("res://src/models/player/test_cpu_brain.gd")
const NAV_GRAPH := preload("res://src/models/player/nav_graph.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var main_scene := (load("res://src/scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main_scene)
	await process_frame
	var menu := main_scene.get_node("PlayerCountMenu") as PlayerCountMenu
	menu._select_player_count(1)
	menu._select_level("classic")
	await process_frame
	root.get_tree().paused = true

	var arena := main_scene.get_node("Arena")
	var manager := arena.get_node("MatchManager") as MatchManager
	var player := arena.get_node("Player2") as PlayerController
	var balloon := arena.get_node("Balloon") as BalloonController
	manager.match_state = MatchManager.MatchState.ACTIVE
	manager.accepting_gameplay_input = true
	manager.expected_balloon_player = player
	player.bot_enabled = true
	player.global_position = Vector2(160.0, 144.0)
	player.velocity = Vector2.ZERO
	balloon.freeze = true
	balloon.waiting_for_first_touch = false
	balloon.gravity_scale = 0.0
	balloon.linear_velocity = Vector2.ZERO
	balloon.global_position = Vector2(240.0, 100.0)
	balloon.player_contacts_armed = true
	balloon.setup_overlap_player_ids.clear()
	balloon.player_contact_cooldowns.clear()

	var local_brain := LOCAL_BRAIN.new(player) as LocalBrain
	local_brain.reaction_time = 0.0
	local_brain.prediction_error_margin = 0.0
	var local_intent: CPUIntent
	for _step in range(5):
		local_intent = local_brain.decide(0.1)
	if not _expect(
		not local_brain.stationary_balloon_target_active,
		"Local CPU switched targets at, rather than after, the 0.5-second limit."
	):
		return
	balloon.global_position = Vector2(250.0, 100.0)
	local_intent = local_brain.decide(0.01)
	var expected_direction := (
		balloon.global_position - player.global_position
	).normalized()
	if not _expect(
		local_brain.stationary_balloon_target_active
		and local_intent.dash
		and local_intent.dash_direction.is_equal_approx(expected_direction),
		"Local CPU did not target the balloon's current position after it stayed still."
	):
		return

	balloon.global_position = Vector2(240.0, 154.0)
	player.global_position = Vector2(160.0, 134.0)
	local_brain.reset()
	for _step in range(6):
		local_intent = local_brain.decide(0.1)
	if not _expect(
		player.cpu_balloon_contact_suppressed,
		"Local CPU did not suppress a stationary-balloon contact that would launch downward."
	):
		return
	balloon._on_player_contact_area_body_entered(player)
	if not _expect(
		manager.pending_normal_hits.is_empty(),
		"Local CPU queued a downward contact while following the stationary balloon."
	):
		return

	local_brain.reset()
	for _step in range(4):
		local_brain.decide(0.1)
	balloon.linear_velocity = Vector2(2.0, 0.0)
	local_brain.decide(0.1)
	balloon.linear_velocity = Vector2.ZERO
	for _step in range(5):
		local_brain.decide(0.1)
	if not _expect(
		not local_brain.stationary_balloon_target_active,
		"Local CPU did not restart its stationary timer after balloon motion."
	):
		return
	local_brain.decide(0.01)
	manager.expected_balloon_player = manager.player_1
	local_brain.decide(0.1)
	if not _expect(
		not local_brain.stationary_balloon_target_active
		and player.cpu_balloon_contact_suppressed,
		"Stationary tracking did not reset or preserve safe positioning on the rival's turn."
	):
		return

	manager.expected_balloon_player = player
	player.global_position = Vector2(160.0, 144.0)
	balloon.global_position = Vector2(240.0, 140.0)
	balloon.linear_velocity = Vector2.ZERO
	var graph := NAV_GRAPH.new() as NavGraph
	if not _expect(
		graph.load_graph({
			"schema_version": NAV_GRAPH.LEGACY_SCHEMA_VERSION,
			"level": "classic",
			"nodes": [
				{"id": 1, "position": {"x": 160.0, "y": 144.0}},
				{"id": 2, "position": {"x": 240.0, "y": 144.0}},
			],
			"edges": [
				{"from": 1, "to": 2, "action": "WALK", "cost": 1.0, "bidirectional": true},
			],
		}, "classic"),
		"Stationary-balloon route fixture graph did not load."
	):
		return
	var test_brain := TEST_CPU_BRAIN.new(player, graph) as TestCPUBrain
	test_brain.fallback_brain.reaction_time = 0.0
	test_brain.fallback_brain.prediction_error_margin = 0.0
	var test_intent: CPUIntent
	for _step in range(5):
		test_intent = test_brain.decide(0.1)
	test_intent = test_brain.decide(0.01)
	if not _expect(
		test_brain.fallback_brain.stationary_balloon_target_active
		and test_brain.target_position == balloon.global_position
		and test_brain.target_node == 2
		and test_intent.horizontal > 0.0,
		"Test CPU did not route toward the stationary balloon's current position."
	):
		return
	balloon.global_position = Vector2(240.0, 100.0)
	balloon.gravity_scale = 0.14
	balloon.linear_velocity = Vector2(0.0, 40.0)
	test_brain.decide(0.01)
	if not _expect(
		not test_brain.fallback_brain.stationary_balloon_target_active
		and test_brain.reason.contains("predicted interception")
		and not test_brain.target_position.is_equal_approx(balloon.global_position),
		"Test CPU did not return to a predicted interception after the balloon resumed moving."
	):
		return

	main_scene.queue_free()
	root.get_tree().paused = false
	await process_frame
	print("Local and Test CPU stationary-balloon targeting, timeout resets, and contact safety verified.")
	quit()
