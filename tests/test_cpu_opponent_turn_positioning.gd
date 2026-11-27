extends SceneTree

const LOCAL_BRAIN := preload("res://src/models/player/local_brain.gd")
const TEST_CPU_BRAIN := preload("res://src/models/player/test_cpu_brain.gd")
const NAV_GRAPH := preload("res://src/models/player/nav_graph.gd")
const TARGET_SELECTOR := preload("res://src/models/player/cpu_node_target_selector.gd")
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
	var menu := main_scene.get_node("PlayerCountMenu") as PlayerCountMenu
	menu._select_player_count(1)
	menu._select_level("classic")
	await process_frame
	root.get_tree().paused = true

	var arena: Node = main_scene.get_node("Arena")
	var player := arena.get_node("Player2") as PlayerController
	var manager := arena.get_node("MatchManager") as MatchManager
	var balloon := arena.get_node("Balloon") as BalloonController
	player.bot_enabled = true
	manager.match_state = MatchManager.MatchState.ACTIVE
	manager.expected_balloon_player = manager.player_1
	balloon.player_contacts_armed = true
	balloon.setup_overlap_player_ids.clear()
	balloon.player_contact_cooldowns.clear()
	balloon.pending_contact_impulses.clear()
	balloon.linear_velocity = Vector2(18.0, -24.0)

	var local_brain := LOCAL_BRAIN.new(player) as LocalBrain
	if not _assert_turn_contacts_blocked(player, balloon, manager, local_brain, "LocalBrain"):
		return
	var test_brain := TEST_CPU_BRAIN.new(player) as TestCPUBrain
	if not _assert_turn_contacts_blocked(player, balloon, manager, test_brain, "TestCPUBrain"):
		return

	manager.expected_balloon_player = player
	local_brain.decide(1.0 / 60.0)
	if not _expect(
		not player.get_collision_exceptions().has(balloon),
		"LocalBrain did not restore balloon collision on the CPU's turn."
	):
		return
	test_brain.decide(1.0 / 60.0)
	if not _expect(
		not player.get_collision_exceptions().has(balloon),
		"TestCPUBrain did not restore balloon collision on the CPU's turn."
	):
		return

	player.is_dashing = false
	player.global_position = Vector2(80.0, 190.0)
	manager.expected_balloon_player = manager.player_1
	balloon.waiting_for_first_touch = false
	balloon.gravity_scale = 0.0
	balloon.global_position = Vector2(240.0, 140.0)
	balloon.linear_velocity = Vector2.ZERO
	local_brain.reaction_time = 0.0
	var local_intent: CPUIntent = local_brain.decide(1.0 / 60.0)
	var trajectory: PackedVector2Array = INTERCEPTION_PREDICTOR.trace(
		balloon, local_brain._get_balloon_bounds(), local_brain.prediction_horizon
	)
	var safe_distance := balloon.player_contact_radius + 3.0 + 8.0
	var local_target: Dictionary = TARGET_SELECTOR.select_local_staging_target(
		player.global_position,
		local_brain._get_player_bounds(),
		trajectory,
		safe_distance
	)
	if not _expect(
		local_target["found"]
		and local_intent.horizontal > 0.0
		and TARGET_SELECTOR.distance_to_trajectory(
			local_target["target_position"], trajectory
		) >= safe_distance,
		"Graphless LocalBrain did not choose a bounded safe staging position near the trajectory."
	):
		return

	var graph := NAV_GRAPH.new()
	if not _expect(
		graph.load_graph(
			{
				"schema_version": 2,
				"level": "staging-test",
				"nodes": [
					{"id": 1, "position": {"x": 80.0, "y": 190.0}},
					{"id": 2, "position": {"x": 160.0, "y": 190.0}},
					{"id": 3, "position": {"x": 240.0, "y": 190.0}},
				],
				"edges": [
					{"from": 1, "to": 2, "action": "WALK", "cost": 80.0, "bidirectional": true},
					{"from": 2, "to": 3, "action": "WALK", "cost": 80.0, "bidirectional": true},
				],
			},
			"staging-test"
		),
		"Failed to load the graph staging fixture."
	):
		return
	test_brain.set_graph(graph)
	var graph_intent: CPUIntent = test_brain.decide(1.0 / 60.0)
	var graph_target: Dictionary = TARGET_SELECTOR.select_staging_target(
		graph,
		player.global_position,
		test_brain.trajectory,
		safe_distance
	)
	if not _expect(
		test_brain.get_decision_state_name() == "POSITION"
		and graph_target["found"]
		and graph_intent.horizontal > 0.0
		and graph_target["trajectory_distance"] >= safe_distance,
		"TestCPUBrain did not route to a reachable safe staging node."
	):
		return

	var blocked_graph := NAV_GRAPH.new()
	if not _expect(
		blocked_graph.load_graph(
			{
				"schema_version": 2,
				"level": "blocked-staging-test",
				"nodes": [{"id": 1, "position": {"x": 80.0, "y": 190.0}}],
				"edges": [],
			},
			"blocked-staging-test"
		),
		"Failed to load the blocked staging fixture."
	):
		return
	test_brain.set_graph(blocked_graph)
	balloon.global_position = player.global_position
	var avoid_intent: CPUIntent = test_brain.decide(1.0 / 60.0)
	if not _expect(
		test_brain.get_decision_state_name() == "AVOID"
		and avoid_intent.horizontal != 0.0,
		"TestCPUBrain did not retain immediate evasion when no safe graph route exists."
	):
		return

	main_scene.queue_free()
	await process_frame
	print("CPU turn contact suppression and safe graphless/graph-backed staging are verified.")
	quit()


func _assert_turn_contacts_blocked(
	player: PlayerController,
	balloon: BalloonController,
	manager: MatchManager,
	brain: CPUBrain,
	brain_name: String
) -> bool:
	player.is_dashing = false
	brain.decide(1.0 / 60.0)
	if not _expect(
		player.cpu_balloon_contact_suppressed
		and player.get_collision_exceptions().has(balloon),
		"%s did not suppress physical balloon contact during the rival's turn." % brain_name
	):
		return false

	var initial_velocity := balloon.linear_velocity
	balloon._on_player_contact_area_body_entered(player)
	if not _expect(
		balloon.pending_contact_impulses.is_empty()
		and manager.pending_normal_hits.is_empty()
		and balloon.linear_velocity == initial_velocity,
		"%s registered or applied an out-of-turn normal contact." % brain_name
	):
		return false

	player.is_dashing = true
	var rescue_accepted := balloon.apply_dash_rescue(player, Vector2.UP)
	balloon._on_player_contact_area_body_entered(player)
	if not _expect(
		not rescue_accepted
		and balloon.pending_contact_impulses.is_empty()
		and manager.pending_dash_rescues.is_empty()
		and balloon.linear_velocity == initial_velocity,
		"%s registered or applied an out-of-turn dash contact." % brain_name
	):
		return false
	return true
