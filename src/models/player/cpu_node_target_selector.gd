class_name CPUNodeTargetSelector
extends RefCounted

const DISTANCE_EPSILON := 0.001
const COST_EPSILON := 0.001
const STAGING_PATH_COST_WEIGHT := 0.25


static func select_target(
	graph: NavGraph, player_position: Vector2, interception_position: Vector2
) -> Dictionary:
	if graph == null or graph.get_point_count() == 0:
		return {"found": false, "start_node": -1, "target_node": -1, "route": PackedInt64Array()}
	var point_ids := graph.get_point_ids()
	point_ids.sort()
	var start_node := -1
	var nearest_distance := INF
	for point_id: int in point_ids:
		var distance := player_position.distance_squared_to(graph.get_point_position(point_id))
		if distance < nearest_distance - DISTANCE_EPSILON or (
			is_equal_approx(distance, nearest_distance) and (start_node < 0 or point_id < start_node)
		):
			nearest_distance = distance
			start_node = point_id

	var best_target := -1
	var best_distance := INF
	var best_path_cost := INF
	var best_path := PackedInt64Array()
	for point_id: int in point_ids:
		var candidate_path := graph.get_id_path(start_node, point_id)
		if candidate_path.is_empty():
			continue
		var distance := interception_position.distance_squared_to(
			graph.get_point_position(point_id)
		)
		var path_cost := _path_cost(graph, candidate_path)
		var is_better := distance < best_distance - DISTANCE_EPSILON
		if is_equal_approx(distance, best_distance):
			is_better = (
				path_cost < best_path_cost - COST_EPSILON
				or (is_equal_approx(path_cost, best_path_cost) and point_id < best_target)
			)
		if is_better or best_target < 0:
			best_target = point_id
			best_distance = distance
			best_path_cost = path_cost
			best_path = candidate_path
	return {
		"found": best_target >= 0,
		"start_node": start_node,
		"target_node": best_target,
		"route": best_path,
	}


static func select_staging_target(
	graph: NavGraph,
	player_position: Vector2,
	trajectory: PackedVector2Array,
	safe_distance: float
) -> Dictionary:
	if graph == null or graph.get_point_count() == 0 or trajectory.is_empty():
		return {"found": false, "start_node": -1, "target_node": -1}

	var start_node := graph.get_nearest_point_id(player_position)
	if start_node < 0:
		return {"found": false, "start_node": -1, "target_node": -1}
	var point_ids := graph.get_point_ids()
	point_ids.sort()
	var best_node := -1
	var best_score := INF
	var best_path_cost := INF
	var best_distance := INF
	var best_route := PackedInt64Array()
	for point_id: int in point_ids:
		var candidate_route := graph.get_id_path(start_node, point_id)
		if candidate_route.is_empty():
			continue
		var position := graph.get_point_position(point_id)
		var trajectory_distance := distance_to_trajectory(position, trajectory)
		if trajectory_distance < safe_distance:
			continue
		var path_cost := _path_cost(graph, candidate_route)
		var score := trajectory_distance + path_cost * STAGING_PATH_COST_WEIGHT
		var is_better := score < best_score - COST_EPSILON
		if is_equal_approx(score, best_score):
			is_better = (
				path_cost < best_path_cost - COST_EPSILON
				or (is_equal_approx(path_cost, best_path_cost) and point_id < best_node)
			)
		if is_better or best_node < 0:
			best_node = point_id
			best_score = score
			best_path_cost = path_cost
			best_distance = trajectory_distance
			best_route = candidate_route
	return {
		"found": best_node >= 0,
		"start_node": start_node,
		"target_node": best_node,
		"target_position": graph.get_point_position(best_node) if best_node >= 0 else Vector2.ZERO,
		"trajectory_distance": best_distance,
		"route": best_route,
	}


static func select_local_staging_target(
	player_position: Vector2,
	arena_bounds: Rect2,
	trajectory: PackedVector2Array,
	safe_distance: float
) -> Dictionary:
	if trajectory.is_empty() or safe_distance <= 0.0:
		return {"found": false, "target_position": player_position}
	var candidate_y := clampf(
		player_position.y, arena_bounds.position.y, arena_bounds.end.y
	)
	var best_position := player_position
	var best_score := INF
	var best_travel_distance := INF
	var lateral_offset := safe_distance * 1.25
	for trace_position: Vector2 in trajectory:
		for side in [-1.0, 1.0]:
			var candidate := Vector2(
				clampf(
					trace_position.x + lateral_offset * side,
					arena_bounds.position.x,
					arena_bounds.end.x
				),
				candidate_y
			)
			var trajectory_distance := distance_to_trajectory(candidate, trajectory)
			if trajectory_distance < safe_distance:
				continue
			var travel_distance := candidate.distance_to(player_position)
			var score := trajectory_distance + travel_distance * STAGING_PATH_COST_WEIGHT
			if (
				score < best_score - COST_EPSILON
				or (
					is_equal_approx(score, best_score)
					and (travel_distance < best_travel_distance - COST_EPSILON)
				)
			):
				best_position = candidate
				best_score = score
				best_travel_distance = travel_distance
	return {
		"found": best_score < INF,
		"target_position": best_position,
		"trajectory_distance": distance_to_trajectory(best_position, trajectory),
	}


static func distance_to_trajectory(position: Vector2, trajectory: PackedVector2Array) -> float:
	if trajectory.is_empty():
		return INF
	if trajectory.size() == 1:
		return position.distance_to(trajectory[0])
	var nearest_distance := INF
	for index in range(trajectory.size() - 1):
		var start := trajectory[index]
		var segment := trajectory[index + 1] - start
		var fraction := clampf(
			(position - start).dot(segment) / maxf(segment.length_squared(), 0.001),
			0.0,
			1.0
		)
		nearest_distance = minf(nearest_distance, position.distance_to(start + segment * fraction))
	return nearest_distance


static func _path_cost(graph: NavGraph, path: PackedInt64Array) -> float:
	var result := 0.0
	for index in range(path.size() - 1):
		result += graph.get_edge_cost(int(path[index]), int(path[index + 1]))
	return result
