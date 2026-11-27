extends SceneTree

const NAV_GRAPH_REPOSITORY := preload("res://src/models/player/nav_graph_repository.gd")
const NAV_GRAPH_BRAIN := preload("res://src/models/player/nav_graph_brain.gd")
const NAV_GRAPH_SCRIPT := preload("res://src/models/player/nav_graph.gd")
const SURFACE_TECHNIQUES := preload("res://src/models/player/player_surface_techniques.gd")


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
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_player_count(2)
	menu._select_level("classic")
	await process_frame
	var arena: Node = main_scene.get_node("Arena")
	var manager := arena.get_node("MatchManager") as MatchManager
	var player := arena.get_node("Player2") as PlayerController
	var balloon := arena.get_node("Balloon") as BalloonController
	var level_manager := arena.get_node("LevelManager") as LevelManager
	var graph := level_manager.active_nav_graph
	manager.match_state = MatchManager.MatchState.ACTIVE
	manager.accepting_gameplay_input = true
	manager.round_intermission = 0.0
	manager.expected_balloon_player = player
	balloon.freeze = true
	balloon.collision_layer = 0
	balloon.collision_mask = 0
	player.bot_enabled = true

	var floor_node := graph.get_nearest_point_id(level_manager.active_arena.player_1_spawn)
	var platform_node := _find_platform_pair(graph, floor_node)
	if not _expect(platform_node >= 0, "Classic graph has no verified jump/drop-through pair."):
		return
	var floor_position := graph.get_point_position(floor_node)
	player.reset_for_round(floor_position)
	for _frame in range(3):
		await physics_frame
	var route_brain := NAV_GRAPH_BRAIN.new() as NavGraphBrain
	player.cpu_controller.set_brain(route_brain)
	if not _expect(
		route_brain.configure(player, graph, floor_node, platform_node),
		"Could not configure the route from floor to one-way platform: %s"
		% route_brain.last_error
	):
		return
	if not await _wait_for_route(route_brain, 180):
		return
	if not _expect(
		player.is_on_floor()
		and SURFACE_TECHNIQUES.is_on_one_way_platform(player)
		and player.global_position.distance_to(graph.get_point_position(platform_node)) <= 8.0,
		"CPU did not finish the upward transition on the one-way platform."
	):
		return

	if not _expect(
		route_brain.configure(player, graph, platform_node, floor_node),
		"Could not configure the return drop-through route: %s" % route_brain.last_error
	):
		return
	if not await _wait_for_route(route_brain, 120):
		return
	if not _expect(
		player.is_on_floor()
		and not SURFACE_TECHNIQUES.is_on_one_way_platform(player)
		and player.global_position.distance_to(floor_position) <= 8.0,
		"CPU did not complete the down+jump transition back to the floor."
	):
		return

	if not await _verify_stall_and_unreachable_route(player):
		return
	main_scene.queue_free()
	await process_frame
	print("CPU completed a jump/drop-through route and reported blocked or unreachable routes.")
	quit()


func _find_platform_pair(graph: NavGraph, floor_node: int) -> int:
	for point_id: int in graph.get_point_ids():
		if (
			graph.get_edge_action(floor_node, point_id) == "JUMP"
			and graph.get_edge_action(point_id, floor_node) == "DROP_THROUGH"
		):
			return point_id
	return -1


func _wait_for_route(brain: NavGraphBrain, max_frames: int) -> bool:
	for _frame in range(max_frames):
		if brain.route_complete or brain.route_stalled:
			break
		await physics_frame
	return _expect(
		brain.route_complete and not brain.route_stalled,
		"CPU route did not complete: %s" % brain.last_error
	)


func _verify_stall_and_unreachable_route(
	player: PlayerController
) -> bool:
	player.reset_for_round(Vector2(16.0, 152.0))
	await physics_frame
	var stalled_graph := NAV_GRAPH_SCRIPT.new() as NavGraph
	var start := player.global_position
	if not _expect(
		stalled_graph.load_graph({
			"schema_version": NAV_GRAPH_SCRIPT.SCHEMA_VERSION,
			"level": "classic",
			"nodes": [
				{"id": 1, "position": {"x": start.x, "y": start.y}, "kind": "support"},
				{"id": 2, "position": {"x": -40.0, "y": 152.0}, "kind": "support"},
			],
			"edges": [{"from": 1, "to": 2, "action": "WALK", "cost": 1.0}],
		}),
		"Stalled-route fixture graph failed to load."
	):
		return false
	var brain := NAV_GRAPH_BRAIN.new() as NavGraphBrain
	player.cpu_controller.set_brain(brain)
	if not _expect(brain.configure(player, stalled_graph, 1, 2), "Stalled route did not configure."):
		return false
	for _frame in range(120):
		if brain.route_stalled:
			break
		await physics_frame
	if not _expect(
		brain.route_stalled and brain.last_error.contains("stalled"),
		"Blocked route did not report stalled progress."
	):
		return false

	var unreachable_graph := NAV_GRAPH_SCRIPT.new() as NavGraph
	if not _expect(
		unreachable_graph.load_graph({
			"schema_version": NAV_GRAPH_SCRIPT.SCHEMA_VERSION,
			"level": "classic",
			"nodes": [
				{
					"id": 1,
					"position": {"x": player.global_position.x, "y": player.global_position.y},
					"kind": "support",
				},
				{"id": 2, "position": {"x": 80.0, "y": 104.0}, "kind": "support"},
			],
			"edges": [],
		}),
		"Unreachable-route fixture graph failed to load."
	):
		return false
	var unreachable_brain := NAV_GRAPH_BRAIN.new() as NavGraphBrain
	return _expect(
		not unreachable_brain.configure(
			player, unreachable_graph, 1, 2
		)
		and unreachable_brain.last_error.contains("No route connects"),
		"Unreachable route was not rejected with an actionable diagnostic."
	)
