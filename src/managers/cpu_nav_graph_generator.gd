class_name CPUNavGraphGenerator
extends RefCounted

const NODE_GENERATOR := preload("res://src/managers/cpu_nav_graph_node_generator.gd")
const MOVEMENT_PROBE := preload("res://src/managers/cpu_movement_probe.gd")
const NAV_GRAPH_SCRIPT := preload("res://src/models/player/nav_graph.gd")
const MAX_EDGE_DISTANCE := 180.0
const MAX_HORIZONTAL_DISTANCE := 80.0
const MAX_WALK_DISTANCE := 24.0
const MAX_VERTICAL_DISTANCE := 150.0
const MAX_DROP_DISTANCE := 180.0
const MAX_WALL_APPROACH_DISTANCE := 32.0
const MAX_WALL_JUMP_HORIZONTAL_DISTANCE := 72.0
const MAX_WALL_JUMP_VERTICAL_DISTANCE := 120.0
const MAX_CLIMB_VERTICAL_DISTANCE := 64.0
const LEVEL_TOLERANCE := 3.0


static func generate_graph(tree: SceneTree, arena_data: ArenaData) -> Dictionary:
	var node_result: Dictionary = await NODE_GENERATOR.generate_nodes(tree, arena_data)
	var nodes: Array = node_result.get("nodes", [])
	if nodes.is_empty():
		return {"graph": {}, "error": str(node_result.get("error", "No support nodes found."))}

	var edges: Array[Dictionary] = []
	var probe_count := 0
	for from_node: Dictionary in nodes:
		for to_node: Dictionary in nodes:
			if int(from_node.id) == int(to_node.id):
				continue
			var movements := _candidate_movements(from_node, to_node, nodes)
			for movement: String in movements:
				var probe_result: Dictionary = await MOVEMENT_PROBE.run(
					tree, arena_data, _make_probe_request(from_node, to_node, movement)
				)
				probe_count += 1
				if probe_result.is_empty():
					return {
						"graph": {},
						"error": "Movement probe failed for %s edge %d -> %d."
						% [movement, from_node.id, to_node.id],
					}
				if (
					probe_result.get("action_started", false)
					and probe_result.get("landed", false)
					and probe_result.get("target_reached", false)
				):
					var cost := (
						float(probe_result.physics_frames_elapsed)
						* float(probe_result.physics_delta)
					)
					edges.append({
						"from": int(from_node.id),
						"to": int(to_node.id),
						"action": _action_for_movement(movement),
						"cost": maxf(cost, 0.001),
					})
					break

	edges.sort_custom(_edge_precedes)
	var graph := {
		"schema_version": NAV_GRAPH_SCRIPT.SCHEMA_VERSION,
		"level": arena_data.id,
		"nodes": nodes,
		"edges": edges,
	}
	return {
		"graph": graph,
		"probe_count": probe_count,
		"node_generation": node_result,
		"error": "",
	}


static func _candidate_movements(
	from_node: Dictionary,
	to_node: Dictionary,
	nodes: Array,
) -> Array[String]:
	var result: Array[String] = []
	var from_position: Vector2 = _node_position(from_node)
	var to_position: Vector2 = _node_position(to_node)
	var offset := to_position - from_position
	var from_kind := str(from_node.get("kind", "support"))
	var to_kind := str(to_node.get("kind", "support"))
	if from_kind == "wall_contact":
		if (
			to_kind == "wall_contact"
			and from_node.get("wall_side", "") == to_node.get("wall_side", "")
			and absf(offset.x) <= LEVEL_TOLERANCE
			and absf(offset.y) > LEVEL_TOLERANCE
			and absf(offset.y) <= MAX_CLIMB_VERTICAL_DISTANCE
			and _is_nearest_wall_anchor(from_node, to_node, nodes)
		):
			result.append("climb")
		if (
			to_kind == "support"
			and offset.y < -LEVEL_TOLERANCE
			and -offset.y <= MAX_WALL_JUMP_VERTICAL_DISTANCE
			and absf(offset.x) <= MAX_WALL_JUMP_HORIZONTAL_DISTANCE
			and offset.length() <= MAX_EDGE_DISTANCE
			and _is_nearest_on_surface(from_node, to_node, offset.x, nodes)
		):
			result.append("wall_jump")
		return result
	if absf(offset.x) > MAX_HORIZONTAL_DISTANCE:
		return result
	if to_kind == "wall_contact":
		if (
			from_kind != "support"
			or absf(offset.x) > MAX_WALL_APPROACH_DISTANCE
			or offset.length() > MAX_EDGE_DISTANCE
		):
			return result
		if absf(offset.y) <= LEVEL_TOLERANCE and absf(offset.x) <= MAX_WALK_DISTANCE:
			result.append("walk")
		elif (
			offset.y < -LEVEL_TOLERANCE
			and -offset.y <= MAX_VERTICAL_DISTANCE
			and absf(offset.x) > 0.0
		):
			result.append("jump")
			result.append("dash")
		elif (
			offset.y > LEVEL_TOLERANCE
			and offset.y <= MAX_DROP_DISTANCE
			and bool(from_node.get("one_way", false))
			and absf(offset.x) <= MAX_WALK_DISTANCE
		):
			result.append("drop_through")
		elif offset.y > LEVEL_TOLERANCE and absf(offset.x) > 0.0:
			if _is_surface_edge(from_node, offset.x, nodes):
				result.append("fall")
		return result
	if (
		offset.y > LEVEL_TOLERANCE
		and offset.y <= MAX_DROP_DISTANCE
		and bool(from_node.get("one_way", false))
		and absf(offset.x) <= MAX_WALK_DISTANCE
	):
		result.append("drop_through")
		return result
	if offset.length() > MAX_EDGE_DISTANCE:
		return result
	if absf(offset.y) <= LEVEL_TOLERANCE and absf(offset.x) <= MAX_WALK_DISTANCE:
		result.append("walk")
	elif (
		absf(offset.y) <= MAX_VERTICAL_DISTANCE
		and offset.y > LEVEL_TOLERANCE
		and absf(offset.x) > 0.0
	):
		if (
			absf(offset.x) <= MAX_WALK_DISTANCE * 2.0
			and _is_surface_edge(from_node, offset.x, nodes)
		):
			result.append("fall")
	elif (
		absf(offset.y) <= MAX_VERTICAL_DISTANCE
		and offset.y < -LEVEL_TOLERANCE
		and absf(offset.x) <= MAX_HORIZONTAL_DISTANCE
	):
		if _is_nearest_on_surface(from_node, to_node, offset.x, nodes):
			result.append("jump")
			result.append("dash")
	return result


static func _is_surface_edge(from_node: Dictionary, direction: float, nodes: Array) -> bool:
	var from_position: Vector2 = _node_position(from_node)
	for other_node: Dictionary in nodes:
		if int(other_node.id) == int(from_node.id):
			continue
		var other_position: Vector2 = _node_position(other_node)
		if (
			absf(other_position.y - from_position.y) <= LEVEL_TOLERANCE
			and signf(other_position.x - from_position.x) == signf(direction)
			and absf(other_position.x - from_position.x) <= MAX_WALK_DISTANCE * 1.5
		):
			return false
	return true


static func _is_nearest_on_surface(
	from_node: Dictionary,
	to_node: Dictionary,
	direction: float,
	nodes: Array,
) -> bool:
	var from_position: Vector2 = _node_position(from_node)
	var to_position: Vector2 = _node_position(to_node)
	for other_node: Dictionary in nodes:
		if int(other_node.id) == int(from_node.id) or int(other_node.id) == int(to_node.id):
			continue
		if str(other_node.get("kind", "support")) != "support":
			continue
		var other_position: Vector2 = _node_position(other_node)
		if (
			absf(other_position.y - to_position.y) <= LEVEL_TOLERANCE
			and signf(other_position.x - from_position.x) == signf(direction)
			and absf(other_position.x - from_position.x) < absf(to_position.x - from_position.x)
		):
			return false
	return true


static func _is_nearest_wall_anchor(
	from_node: Dictionary,
	to_node: Dictionary,
	nodes: Array,
) -> bool:
	var from_position: Vector2 = _node_position(from_node)
	var to_position: Vector2 = _node_position(to_node)
	var vertical_direction := signf(to_position.y - from_position.y)
	for other_node: Dictionary in nodes:
		if (
			int(other_node.id) == int(from_node.id)
			or int(other_node.id) == int(to_node.id)
			or str(other_node.get("kind", "support")) != "wall_contact"
			or other_node.get("wall_side", "") != from_node.get("wall_side", "")
		):
			continue
		var other_position: Vector2 = _node_position(other_node)
		if (
			absf(other_position.x - from_position.x) <= LEVEL_TOLERANCE
			and signf(other_position.y - from_position.y) == vertical_direction
			and absf(other_position.y - from_position.y) < absf(to_position.y - from_position.y)
		):
			return false
	return true


static func _make_probe_request(
	from_node: Dictionary,
	to_node: Dictionary,
	movement: String,
) -> Dictionary:
	var offset := _node_position(to_node) - _node_position(from_node)
	return {
		"movement": movement,
		"start_position": _vector_to_json(_node_position(from_node)),
		"target_position": _vector_to_json(_node_position(to_node)),
		"horizontal": signf(offset.x),
		"direction": _vector_to_json(offset.normalized()),
		"start_kind": str(from_node.get("kind", "support")),
		"start_wall_side": str(from_node.get("wall_side", "")),
		"target_kind": str(to_node.get("kind", "support")),
		"target_wall_side": str(to_node.get("wall_side", "")),
	}


static func _node_position(node: Dictionary) -> Vector2:
	var position: Dictionary = node.position
	return Vector2(float(position.x), float(position.y))


static func _vector_to_json(value: Vector2) -> Dictionary:
	return {"x": value.x, "y": value.y}


static func _action_for_movement(movement: String) -> String:
	match movement:
		"walk":
			return "WALK"
		"jump":
			return "JUMP"
		"dash":
			return "DASH"
		"fall":
			return "FALL"
		"drop_through":
			return "DROP_THROUGH"
		"wall_jump":
			return "WALL_JUMP"
		"climb":
			return "CLIMB"
	return ""


static func _edge_precedes(left: Dictionary, right: Dictionary) -> bool:
	return (
		left.from < right.from
		or (left.from == right.from and left.to < right.to)
	)
