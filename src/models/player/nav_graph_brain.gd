class_name NavGraphBrain
extends CPUBrain

const ARRIVAL_RADIUS := 8.0
const START_NODE_TOLERANCE := 24.0
const STALL_TIMEOUT := 1.5
const MIN_PROGRESS_DISTANCE := 2.0
const SurfaceTechniques = preload("res://src/models/player/player_surface_techniques.gd")
const MovementConstants = preload("res://src/models/player/player_movement_constants.gd")

var player: PlayerController
var graph: NavGraph
var route: PackedInt64Array
var route_index: int = 0
var action_started: bool = false
var route_complete: bool = false
var route_stalled: bool = false
var last_error: String = ""
var _watched_edge: String = ""
var _last_progress_position := Vector2.ZERO
var _stalled_time := 0.0


func configure(
	route_player: PlayerController,
	nav_graph: NavGraph,
	start_node: int,
	destination_node: int
) -> bool:
	last_error = ""
	if route_player == null or nav_graph == null:
		return _reject("Route requires a player and a navigation graph.")
	if not nav_graph.has_point(start_node) or not nav_graph.has_point(destination_node):
		return _reject("Route start or destination node does not exist.")
	if route_player.global_position.distance_to(nav_graph.get_point_position(start_node)) \
		> START_NODE_TOLERANCE:
		return _reject("Player is not near the requested route start node.")
	var candidate_route := nav_graph.get_id_path(start_node, destination_node)
	if candidate_route.is_empty():
		return _reject("No route connects the requested start and destination nodes.")
	player = route_player
	graph = nav_graph
	route = candidate_route
	route_index = 0
	action_started = false
	route_complete = route.size() == 1
	route_stalled = false
	_watched_edge = ""
	_last_progress_position = player.global_position
	_stalled_time = 0.0
	return true


func decide(_delta: float) -> CPUIntent:
	var intent := CPUIntent.new()
	if (
		route_complete
		or route_stalled
		or route.size() < 2
		or not is_instance_valid(player)
	):
		state = State.INACTIVE
		return intent
	state = State.CPU_TURNO_PROPIO

	while route_index < route.size() - 1:
		var next_node := int(route[route_index + 1])
		if not _has_reached_node(next_node):
			break
		route_index += 1
		action_started = false
	if route_index >= route.size() - 1:
		route_complete = true
		state = State.INACTIVE
		return intent

	var from_id := int(route[route_index])
	var to_id := int(route[route_index + 1])
	var target_position := graph.get_point_position(to_id)
	if _track_route_progress(from_id, to_id, target_position, _delta):
		return intent
	var offset := target_position - player.global_position
	intent.horizontal = signf(offset.x) if absf(offset.x) > ARRIVAL_RADIUS else 0.0
	match graph.get_edge_action(from_id, to_id):
		"WALK":
			pass
		"JUMP":
			if not action_started and player.is_on_floor():
				intent.jump = true
				action_started = true
		"FALL":
			pass
		"DASH":
			if (
				action_started
				and player.movement_state != PlayerController.MovementState.DASH
				and player.dash_available
				and player.dash_cooldown_timer <= 0.0
			):
				action_started = false
			if not action_started and player.dash_available and player.dash_cooldown_timer <= 0.0:
				intent.dash = true
				intent.dash_direction = offset.normalized()
				action_started = true
		"DROP_THROUGH":
			if not action_started:
				if player.is_on_floor() and SurfaceTechniques.is_on_one_way_platform(player):
					intent.down = true
					intent.jump = true
					action_started = true
				elif not player.is_on_floor():
					intent.down = true
			elif player.platform_drop_timer > 0.0 or not player.is_on_floor():
				intent.down = true
		"WALL_JUMP":
			var wall_direction: float = player._wall_direction_within(
				MovementConstants.WALL_CHECK_DIST
			)
			var expected_direction := _wall_direction_for_side(graph.get_wall_side(from_id))
			if not action_started and wall_direction == expected_direction:
				intent.horizontal = wall_direction
				intent.jump = true
				action_started = true
			elif not action_started and expected_direction != 0.0:
				intent.horizontal = -expected_direction
		"CLIMB":
			var climb_direction: float = player._climbable_wall_direction_within(
				MovementConstants.CLIMB_CHECK_DIST
			)
			var expected_climb_direction := _wall_direction_for_side(
				graph.get_wall_side(from_id)
			)
			if climb_direction == expected_climb_direction:
				intent.grab = true
				intent.up = target_position.y < player.global_position.y - ARRIVAL_RADIUS
				intent.down = target_position.y > player.global_position.y + ARRIVAL_RADIUS
	return intent


func _has_reached_node(node_id: int) -> bool:
	if player.global_position.distance_to(graph.get_point_position(node_id)) > ARRIVAL_RADIUS:
		return false
	if graph.get_node_kind(node_id) != "wall_contact":
		return player.is_on_floor()
	var expected_direction := _wall_direction_for_side(graph.get_wall_side(node_id))
	return (
		expected_direction != 0.0
		and player._wall_direction_within(MovementConstants.WALL_CHECK_DIST)
		== expected_direction
	)


func _wall_direction_for_side(wall_side: String) -> float:
	match wall_side:
		"left":
			return -1.0
		"right":
			return 1.0
	return 0.0


func _track_route_progress(
	from_id: int,
	to_id: int,
	target_position: Vector2,
	delta: float
) -> bool:
	var edge_key := "%d>%d" % [from_id, to_id]
	if edge_key != _watched_edge:
		_watched_edge = edge_key
		_last_progress_position = player.global_position
		_stalled_time = 0.0
		return false
	if player.global_position.distance_to(_last_progress_position) >= MIN_PROGRESS_DISTANCE:
		_last_progress_position = player.global_position
		_stalled_time = 0.0
		return false
	_stalled_time += delta
	if _stalled_time < STALL_TIMEOUT:
		return false
	route_stalled = true
	last_error = (
		"Route stalled on edge %d -> %d before reaching %s."
		% [from_id, to_id, target_position]
	)
	state = State.INACTIVE
	return true


func reset() -> void:
	state = State.INACTIVE
	route_index = 0
	action_started = false
	route_complete = route.size() == 1
	route_stalled = false
	last_error = ""
	_watched_edge = ""
	_stalled_time = 0.0


func _reject(message: String) -> bool:
	last_error = message
	return false
