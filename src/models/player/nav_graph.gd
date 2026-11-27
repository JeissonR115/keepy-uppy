class_name NavGraph
extends AStar2D

const SCHEMA_VERSION := 4
const PREVIOUS_SCHEMA_VERSION := 3
const LEGACY_SCHEMA_VERSION := 2
const NODE_KINDS := ["support", "wall_contact"]
const EDGE_ACTIONS := [
	"WALK",
	"JUMP",
	"DASH",
	"FALL",
	"DROP_THROUGH",
	"WALL_JUMP",
	"CLIMB",
]

var level_id: String = ""
var last_error: String = ""
var _node_metadata: Dictionary = {}
var _edge_metadata: Dictionary = {}
var _undirected_connections: Dictionary = {}


func load_graph(graph: Dictionary, expected_level: String = "") -> bool:
	last_error = ""
	var version: Variant = graph.get("schema_version")
	if (
		not _is_integer(version)
		or int(version) not in [
			LEGACY_SCHEMA_VERSION,
			PREVIOUS_SCHEMA_VERSION,
			SCHEMA_VERSION,
		]
	):
		return _reject(
			"Graph schema_version must be %d, %d, or %d."
			% [LEGACY_SCHEMA_VERSION, PREVIOUS_SCHEMA_VERSION, SCHEMA_VERSION]
		)
	var graph_level: Variant = graph.get("level")
	if typeof(graph_level) != TYPE_STRING or graph_level.strip_edges().is_empty():
		return _reject("Graph level must be a non-empty string.")
	if not expected_level.is_empty() and graph_level != expected_level:
		return _reject("Graph level '%s' does not match expected level '%s'." % [graph_level, expected_level])

	var nodes: Variant = graph.get("nodes")
	if not nodes is Array or nodes.is_empty():
		return _reject("Graph nodes must be a non-empty array.")
	var parsed_nodes: Array[Dictionary] = []
	var point_ids: Dictionary = {}
	for index in range(nodes.size()):
		var node_data: Variant = nodes[index]
		if not node_data is Dictionary:
			return _reject("Graph node at index %d must be an object." % index)
		var point_id: Variant = node_data.get("id")
		if not _is_integer(point_id):
			return _reject("Graph node at index %d requires an integer id." % index)
		var id := int(point_id)
		if point_ids.has(id):
			return _reject("Graph contains duplicate node id %d." % id)
		var position_data: Variant = node_data.get("position")
		if not _is_vector2(position_data):
			return _reject("Graph node %d requires a finite position with x and y." % id)
		var node_kind: Variant = node_data.get("kind", "support")
		if (
			(int(version) >= PREVIOUS_SCHEMA_VERSION and not node_data.has("kind"))
			or (
				int(version) >= PREVIOUS_SCHEMA_VERSION
				and typeof(node_kind) != TYPE_STRING
			)
			or not NODE_KINDS.has(node_kind)
		):
			return _reject("Graph node %d has an unsupported kind." % id)
		var wall_side: Variant = node_data.get("wall_side", "")
		if node_kind == "wall_contact":
			if typeof(wall_side) != TYPE_STRING or wall_side not in ["left", "right"]:
				return _reject("Wall-contact node %d requires wall_side 'left' or 'right'." % id)
		elif node_data.has("wall_side"):
			return _reject("Support node %d must not define wall_side." % id)
		point_ids[id] = true
		parsed_nodes.append(
			{
				"id": id,
				"position": Vector2(float(position_data["x"]), float(position_data["y"])),
				"kind": node_kind,
				"wall_side": wall_side,
			}
		)

	var edges: Variant = graph.get("edges")
	if not edges is Array:
		return _reject("Graph edges must be an array.")
	var parsed_edges: Array[Dictionary] = []
	var edge_keys: Dictionary = {}
	for index in range(edges.size()):
		var edge_data: Variant = edges[index]
		if not edge_data is Dictionary:
			return _reject("Graph edge at index %d must be an object." % index)
		var from_value: Variant = edge_data.get("from")
		var to_value: Variant = edge_data.get("to")
		if not _is_integer(from_value) or not _is_integer(to_value):
			return _reject("Graph edge at index %d requires integer from and to ids." % index)
		var from_id := int(from_value)
		var to_id := int(to_value)
		if not point_ids.has(from_id) or not point_ids.has(to_id):
			return _reject("Graph edge %d -> %d references an unknown node." % [from_id, to_id])
		if from_id == to_id:
			return _reject("Graph edge %d -> %d must connect distinct nodes." % [from_id, to_id])
		var action: Variant = edge_data.get("action")
		if (
			typeof(action) != TYPE_STRING
			or not EDGE_ACTIONS.has(action)
			or (action == "CLIMB" and int(version) < SCHEMA_VERSION)
		):
			return _reject("Graph edge %d -> %d has an unsupported action." % [from_id, to_id])
		var cost: Variant = edge_data.get("cost")
		if not _is_number(cost) or not is_finite(float(cost)) or float(cost) <= 0.0:
			return _reject("Graph edge %d -> %d cost must be finite and positive." % [from_id, to_id])
		var bidirectional: Variant = edge_data.get("bidirectional", false)
		if typeof(bidirectional) != TYPE_BOOL:
			return _reject("Graph edge %d -> %d bidirectional must be boolean." % [from_id, to_id])

		var forward_key := _edge_key(from_id, to_id)
		var reverse_key := _edge_key(to_id, from_id)
		if edge_keys.has(forward_key):
			return _reject("Graph contains duplicate edge %d -> %d." % [from_id, to_id])
		if bidirectional and edge_keys.has(reverse_key):
			return _reject("Bidirectional edge %d -> %d duplicates a reverse edge." % [from_id, to_id])
		edge_keys[forward_key] = true
		parsed_edges.append(
			{"from": from_id, "to": to_id, "action": action, "cost": float(cost)}
		)
		if bidirectional:
			edge_keys[reverse_key] = true
			parsed_edges.append(
				{"from": to_id, "to": from_id, "action": action, "cost": float(cost)}
			)

	clear()
	_node_metadata.clear()
	_edge_metadata.clear()
	_undirected_connections.clear()
	for node_data: Dictionary in parsed_nodes:
		var point_id: int = node_data["id"]
		add_point(point_id, node_data["position"])
		_node_metadata[point_id] = {
			"kind": node_data["kind"],
			"wall_side": node_data["wall_side"],
		}
		_undirected_connections[point_id] = []
	for edge_data: Dictionary in parsed_edges:
		var from_id: int = edge_data["from"]
		var to_id: int = edge_data["to"]
		_edge_metadata[_edge_key(from_id, to_id)] = {
			"action": edge_data["action"],
			"cost": edge_data["cost"],
		}
		_undirected_connections[from_id].append(to_id)
		_undirected_connections[to_id].append(from_id)
		connect_points(from_id, to_id, false)
	level_id = graph_level
	return true


func get_nearest_point_id(position: Vector2) -> int:
	var nearest_id := -1
	var nearest_distance := INF
	for point_id: int in get_point_ids():
		var distance := get_point_position(point_id).distance_squared_to(position)
		if distance < nearest_distance:
			nearest_id = point_id
			nearest_distance = distance
	return nearest_id


func get_node_kind(point_id: int) -> String:
	var metadata: Dictionary = _node_metadata.get(point_id, {})
	return str(metadata.get("kind", ""))


func get_wall_side(point_id: int) -> String:
	var metadata: Dictionary = _node_metadata.get(point_id, {})
	return str(metadata.get("wall_side", ""))


func get_edge_action_counts() -> Dictionary:
	var counts: Dictionary = {}
	for edge: Dictionary in _edge_metadata.values():
		var action := str(edge.action)
		counts[action] = int(counts.get(action, 0)) + 1
	return counts


func get_reachability_diagnostics(start_node_ids: Array[int]) -> Dictionary:
	var reachable: Dictionary = {}
	var frontier: Array[int] = []
	for start_id: int in start_node_ids:
		if has_point(start_id) and not reachable.has(start_id):
			reachable[start_id] = true
			frontier.append(start_id)
	while not frontier.is_empty():
		var current_id: int = frontier.pop_front()
		for next_id: int in get_point_connections(current_id):
			if not reachable.has(next_id):
				reachable[next_id] = true
				frontier.append(next_id)

	var isolated_node_ids: Array[int] = []
	var unreachable_node_ids: Array[int] = []
	var unvisited: Dictionary = {}
	for point_id: int in get_point_ids():
		var incoming_or_outgoing: Array = _undirected_connections[point_id]
		if incoming_or_outgoing.is_empty():
			isolated_node_ids.append(point_id)
		if not reachable.has(point_id):
			unreachable_node_ids.append(point_id)
			unvisited[point_id] = true

	var unreachable_components: Array[Array] = []
	while not unvisited.is_empty():
		var seed_id := int(unvisited.keys()[0])
		var component: Array[int] = [seed_id]
		var component_frontier: Array[int] = [seed_id]
		unvisited.erase(seed_id)
		while not component_frontier.is_empty():
			var current_id: int = component_frontier.pop_front()
			for neighbor_id: int in _undirected_connections[current_id]:
				if unvisited.has(neighbor_id):
					unvisited.erase(neighbor_id)
					component.append(neighbor_id)
					component_frontier.append(neighbor_id)
		component.sort()
		unreachable_components.append(component)

	isolated_node_ids.sort()
	unreachable_node_ids.sort()
	return {
		"isolated_node_ids": isolated_node_ids,
		"unreachable_node_ids": unreachable_node_ids,
		"unreachable_components": unreachable_components,
	}


func get_edge_action(from_id: int, to_id: int) -> String:
	var edge: Dictionary = _edge_metadata.get(_edge_key(from_id, to_id), {})
	return str(edge.get("action", ""))


func get_edge_cost(from_id: int, to_id: int) -> float:
	var edge: Dictionary = _edge_metadata.get(_edge_key(from_id, to_id), {})
	return float(edge.get("cost", 0.0))


func get_edge_count() -> int:
	return _edge_metadata.size()


func _compute_cost(from_id: int, to_id: int) -> float:
	return get_edge_cost(from_id, to_id)


func _estimate_cost(_from_id: int, _to_id: int) -> float:
	return 0.0


func _reject(message: String) -> bool:
	last_error = message
	return false


func _edge_key(from_id: int, to_id: int) -> String:
	return "%d>%d" % [from_id, to_id]


func _is_vector2(value: Variant) -> bool:
	return (
		value is Dictionary
		and value.has("x")
		and value.has("y")
		and _is_number(value["x"])
		and _is_number(value["y"])
		and is_finite(float(value["x"]))
		and is_finite(float(value["y"]))
	)


func _is_integer(value: Variant) -> bool:
	return (
		typeof(value) == TYPE_INT
		or (
			typeof(value) == TYPE_FLOAT
			and is_finite(value)
			and is_equal_approx(float(value), roundf(float(value)))
		)
	)


func _is_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]
