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

	var platform_pair := _find_platform_pair(graph)
	if not _expect(
		platform_pair.size() == 2,
		"Classic graph has no verified jump/drop-through pair.",
	):
		return
	var floor_node := int(platform_pair[0])
	var platform_node := int(platform_pair[1])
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

	var climb_edge := _find_climb_edge(graph)
	if not _expect(
		climb_edge.size() == 2,
		"Generated Classic graph has no verified CLIMB transition."
	):
		return
	var climb_start := int(climb_edge[0])
	var climb_target := int(climb_edge[1])
	player.reset_for_round(graph.get_point_position(climb_start))
	var climb_brain := NAV_GRAPH_BRAIN.new() as NavGraphBrain
	player.cpu_controller.set_brain(climb_brain)
	if not _expect(
		climb_brain.configure(player, graph, climb_start, climb_target),
		"Could not configure the generated CLIMB route: %s" % climb_brain.last_error
	):
		return
	if not await _wait_for_route(climb_brain, 120):
		return
	if not _expect(
		player.global_position.distance_to(graph.get_point_position(climb_target)) <= 8.0
		and player._climbable_wall_direction_within(4.0) != 0.0,
		"CPU did not finish its generated CLIMB route at the wall anchor."
	):
		return

	if not await _verify_stall_and_unreachable_route(player):
		return
	main_scene.queue_free()
	await process_frame
	print("CPU completed jump, drop-through, and climb routes and reported blocked routes.")
	quit()


func _find_platform_pair(graph: NavGraph) -> Array[int]:
	for floor_id: int in graph.get_point_ids():
		for point_id: int in graph.get_point_ids():
			if (
				graph.get_edge_action(floor_id, point_id) == "JUMP"
				and graph.get_edge_action(point_id, floor_id) == "DROP_THROUGH"
			):
				return [floor_id, point_id]
	return []


func _find_climb_edge(graph: NavGraph) -> Array[int]:
	for from_id: int in graph.get_point_ids():
		for to_id: int in graph.get_point_connections(from_id):
			if graph.get_edge_action(from_id, to_id) == "CLIMB":
				return [from_id, to_id]
	return []


func _wait_for_route(brain: NavGraphBrain, max_frames: int) -> bool:
	for _frame in range(max_frames):
		if brain.route_complete or brain.route_stalled:
			break
		await physics_frame
	var current_action := ""
	var current_side := ""
	var current_expected_wall_direction := 0.0
	var current_from_position := Vector2.ZERO
	if brain.graph != null and brain.route_index < brain.route.size() - 1:
		var current_from := int(brain.route[brain.route_index])
		current_action = brain.graph.get_edge_action(
			current_from,
			int(brain.route[brain.route_index + 1])
		)
		current_side = brain.graph.get_wall_side(current_from)
		current_expected_wall_direction = brain._wall_direction_for_side(current_side)
		current_from_position = brain.graph.get_point_position(current_from)
	return _expect(
		brain.route_complete and not brain.route_stalled,
		"CPU route did not complete: action=%s route=%s index=%d from=%s side=%s expected_wall=%s position=%s wall=%s movement=%d grab=%s up=%s down=%s stamina=%s, %s."
		% [
			current_action,
			brain.route,
			brain.route_index,
			current_from_position,
			current_side,
			current_expected_wall_direction,
			brain.player.global_position if is_instance_valid(brain.player) else Vector2.ZERO,
			brain.player._climbable_wall_direction_within(4.0),
			brain.player.movement_state,
			brain.player.cpu_controller.intents.grab,
			brain.player.cpu_controller.intents.up,
			brain.player.cpu_controller.intents.down,
			brain.player.climb_stamina,
			brain.last_error,
		]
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
