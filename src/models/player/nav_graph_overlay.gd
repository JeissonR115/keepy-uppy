class_name NavGraphOverlay
extends Node2D

const EDGE_COLOR := Color(0.35, 0.8, 1.0, 0.75)
const JUMP_EDGE_COLOR := Color(1.0, 0.78, 0.35, 0.85)
const DASH_EDGE_COLOR := Color(1.0, 0.48, 0.78, 0.85)
const FALL_EDGE_COLOR := Color(0.62, 0.9, 0.52, 0.85)
const DROP_EDGE_COLOR := Color(0.4, 0.65, 1.0, 0.9)
const WALL_JUMP_EDGE_COLOR := Color(0.75, 0.45, 1.0, 0.95)
const CLIMB_EDGE_COLOR := Color(0.35, 1.0, 0.8, 0.95)
const NODE_COLOR := Color(0.9, 0.95, 1.0, 1.0)
const WALL_NODE_COLOR := Color(0.45, 1.0, 0.85, 1.0)
const ROUTE_COLOR := Color(1.0, 0.72, 0.24, 1.0)
const PREVIOUS_ROUTE_COLOR := Color(1.0, 0.72, 0.24, 0.24)
const TARGET_COLOR := Color(1.0, 0.3, 0.4, 0.95)
const TRAJECTORY_COLOR := Color(0.75, 0.95, 0.4, 0.9)

var graph: NavGraph
var route: PackedInt64Array
var previous_route := PackedInt64Array()
var target_position: Vector2 = Vector2.ZERO
var predicted_trajectory := PackedVector2Array()
var cpu_position: Vector2 = Vector2.ZERO
var decision_state: String = ""
var decision_reason: String = ""
var show_graph: bool = true
var show_active_route: bool = true
var show_previous_route: bool = true
var show_target: bool = true
var show_trajectory: bool = true
var show_cpu_label: bool = true


func _ready() -> void:
	z_index = 100
	visible = false


func set_graph(nav_graph: NavGraph) -> void:
	graph = nav_graph
	route = PackedInt64Array()
	visible = graph != null
	queue_redraw()


func set_route(route_nodes: PackedInt64Array) -> void:
	route = route_nodes.duplicate()
	queue_redraw()


func set_snapshot(snapshot, cpu: PlayerController = null) -> void:
	if snapshot == null:
		return
	route = snapshot.route.duplicate()
	previous_route = snapshot.previous_route.duplicate()
	target_position = snapshot.target_position
	predicted_trajectory = snapshot.predicted_trajectory.duplicate()
	decision_state = snapshot.state
	decision_reason = snapshot.reason
	if cpu != null:
		cpu_position = to_local(cpu.global_position)
	queue_redraw()


func set_layer_visible(layer_name: String, is_visible: bool) -> void:
	match layer_name:
		"graph":
			show_graph = is_visible
		"active_route":
			show_active_route = is_visible
		"previous_route":
			show_previous_route = is_visible
		"target":
			show_target = is_visible
		"trajectory":
			show_trajectory = is_visible
		"cpu_label":
			show_cpu_label = is_visible
		_:
			return
	queue_redraw()


func clear_graph() -> void:
	graph = null
	route = PackedInt64Array()
	previous_route = PackedInt64Array()
	visible = false
	queue_redraw()


func _draw() -> void:
	if graph != null:
		var point_ids := graph.get_point_ids()
		if show_graph:
			for point_id: int in point_ids:
				var from_position := graph.get_point_position(point_id)
				for connected_id: int in graph.get_point_connections(point_id):
					draw_line(
						from_position,
						graph.get_point_position(connected_id),
						_edge_color(point_id, connected_id),
						1.0,
						true
					)
			for point_id: int in point_ids:
				var is_route_node := route.has(point_id)
				var position := graph.get_point_position(point_id)
				draw_circle(
					position,
					4.0 if is_route_node else 3.0,
					_node_marker_color(point_id, is_route_node)
				)
				if graph.get_node_kind(point_id) == "wall_contact":
					var direction := (
						Vector2.LEFT if graph.get_wall_side(point_id) == "left" else Vector2.RIGHT
					)
					draw_line(
						position,
						position + direction * 7.0,
						WALL_NODE_COLOR,
						1.5,
						true
					)
		if show_previous_route:
			_draw_route(previous_route, PREVIOUS_ROUTE_COLOR, 2.0)
		if show_active_route:
			_draw_route(route, ROUTE_COLOR, 2.5)
	if show_trajectory:
		for index in range(predicted_trajectory.size() - 1):
			draw_line(
				predicted_trajectory[index],
				predicted_trajectory[index + 1],
				TRAJECTORY_COLOR,
				1.5,
				true
			)
	if show_target:
		draw_circle(target_position, 5.0, TARGET_COLOR, false, 1.5, true)
		draw_line(target_position + Vector2(-7.0, 0.0), target_position + Vector2(7.0, 0.0), TARGET_COLOR)
		draw_line(target_position + Vector2(0.0, -7.0), target_position + Vector2(0.0, 7.0), TARGET_COLOR)
	if show_cpu_label and not decision_state.is_empty():
		draw_string(
			ThemeDB.fallback_font,
			cpu_position + Vector2(-18.0, -14.0),
			"CPU %s" % decision_state,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			6,
			TARGET_COLOR
		)


func _draw_route(route_nodes: PackedInt64Array, color: Color, width: float) -> void:
	if graph == null:
		return
	for index in range(route_nodes.size() - 1):
		if not graph.has_point(int(route_nodes[index])) or not graph.has_point(int(route_nodes[index + 1])):
			continue
		var from_id := int(route_nodes[index])
		var to_id := int(route_nodes[index + 1])
		draw_line(
			graph.get_point_position(from_id),
			graph.get_point_position(to_id),
			_route_color(from_id, to_id, color),
			width,
			true
		)


func _node_marker_color(point_id: int, is_route_node: bool) -> Color:
	if is_route_node:
		return ROUTE_COLOR
	return WALL_NODE_COLOR if graph.get_node_kind(point_id) == "wall_contact" else NODE_COLOR


func _edge_color(from_id: int, to_id: int) -> Color:
	match graph.get_edge_action(from_id, to_id):
		"JUMP":
			return JUMP_EDGE_COLOR
		"DASH":
			return DASH_EDGE_COLOR
		"FALL":
			return FALL_EDGE_COLOR
		"DROP_THROUGH":
			return DROP_EDGE_COLOR
		"WALL_JUMP":
			return WALL_JUMP_EDGE_COLOR
		"CLIMB":
			return CLIMB_EDGE_COLOR
	return EDGE_COLOR


func _route_color(from_id: int, to_id: int, default_color: Color) -> Color:
	return (
		WALL_JUMP_EDGE_COLOR
		if graph.get_edge_action(from_id, to_id) == "WALL_JUMP"
		else default_color
	)
