class_name AINavigationPlanner
extends RefCounted

const UNREACHABLE_COST := INF
const DEFAULT_SPEED := 130.0
const DASH_COST_SECONDS := 0.18
const JUMP_COST_SECONDS := 0.32
const CLIMB_COST_PER_PIXEL := 1.0 / 45.0
const HAZARD_RADIUS := 48.0


static func plan(
	navigation: AINavigationMap,
	start: Vector2,
	target: Vector2,
	options: Dictionary = {}
) -> Dictionary:
	if navigation == null or not navigation.available or navigation.surfaces.is_empty():
		return _unreachable("navigation_unavailable")
	var start_surface := _nearest_surface(navigation, start)
	var target_surface := _nearest_surface(navigation, target)
	if start_surface == null or target_surface == null:
		return _unreachable("no_support_region")
	# A balloon is a point target, not a support surface. If it is directly above
	# the current support and inside the controller's validated jump envelope,
	# route from that support instead of snapping the target to an elevated,
	# potentially unreachable platform behind it.
	var direct_jump_height := start_surface.top - target.y
	if (
		start_surface.contains_x(target.x, 1.0)
		and direct_jump_height > 0.0
		and direct_jump_height <= 52.0
	):
		return _route_result(
			start_surface,
			start_surface,
			[start_surface.id],
			[],
			start.distance_to(target) / _speed(options) + JUMP_COST_SECONDS,
			target
		)
	if start_surface.id == target_surface.id:
		return _route_result(
			start_surface,
			target_surface,
			[start_surface.id],
			[],
			start.distance_to(target) / _speed(options),
			target
		)

	var distance_by_id: Dictionary = {start_surface.id: 0.0}
	var previous_by_id: Dictionary = {}
	var previous_transition_by_id: Dictionary = {}
	var open: Array[String] = [start_surface.id]
	var closed: Dictionary = {}
	while not open.is_empty():
		open.sort_custom(func(a: String, b: String) -> bool:
			var cost_a: float = distance_by_id[a]
			var cost_b: float = distance_by_id[b]
			return cost_a < cost_b if not is_equal_approx(cost_a, cost_b) else a < b
		)
		var current_id: String = open.pop_front()
		if closed.has(current_id):
			continue
		closed[current_id] = true
		if current_id == target_surface.id:
			break
		var transitions := _outgoing_transitions(navigation, current_id, options.get("invalid_edge_ids", {}))
		for transition in transitions:
			if not _resource_available(transition, options):
				continue
			var next_id: String = transition.to
			var next_surface := navigation.get_surface_by_id(next_id)
			if next_surface == null or closed.has(next_id):
				continue
			var edge_cost := _transition_cost(transition, options, _surface_point(next_surface))
			if current_id == start_surface.id and String(options.get("movement_state", "normal")) != "normal":
				edge_cost += 0.06
			var candidate_cost: float = distance_by_id[current_id] + edge_cost
			if candidate_cost >= float(distance_by_id.get(next_id, UNREACHABLE_COST)):
				continue
			distance_by_id[next_id] = candidate_cost
			previous_by_id[next_id] = current_id
			previous_transition_by_id[next_id] = transition
			if not open.has(next_id):
				open.append(next_id)

	if not distance_by_id.has(target_surface.id):
		return _unreachable("no_validated_route")
	var surface_ids: Array[String] = [target_surface.id]
	var route_transitions: Array[Dictionary] = []
	var cursor := target_surface.id
	while cursor != start_surface.id:
		route_transitions.push_front(previous_transition_by_id[cursor])
		cursor = previous_by_id[cursor]
		surface_ids.push_front(cursor)
	return _route_result(
		start_surface,
		target_surface,
		surface_ids,
		route_transitions,
		distance_by_id[target_surface.id] + _distance_to_surface(target_surface, target) / _speed(options),
		target
	)


static func command_for_transition(
	transition: Dictionary,
	current_position: Vector2,
	target_position: Vector2
) -> PlayerInputCommand:
	var command := PlayerInputCommand.new()
	var action := String(transition.get("action", ""))
	var horizontal_delta := target_position.x - current_position.x
	command.horizontal = signf(horizontal_delta) if absf(horizontal_delta) > 4.0 else 0.0
	match action:
		"jump", "wall_jump":
			command.held_actions.append(PlayerActionCatalog.ACTION_JUMP)
			command.just_pressed_actions.append(PlayerActionCatalog.ACTION_JUMP)
		"climb":
			command.held_actions.append(PlayerActionCatalog.ACTION_GRAB)
			command.vertical = signf(target_position.y - current_position.y)
		"drop":
			command.vertical = 1.0
			command.held_actions.append(PlayerActionCatalog.ACTION_DOWN)
			command.just_pressed_actions.append(PlayerActionCatalog.ACTION_JUMP)
		"dash":
			command.vertical = signf(target_position.y - current_position.y)
			command.just_pressed_actions.append(PlayerActionCatalog.ACTION_DASH)
	return command


static func _nearest_surface(navigation: AINavigationMap, point: Vector2) -> AINavigationSurface:
	var best: AINavigationSurface
	var best_cost := INF
	for surface in navigation.surfaces:
		var projected_x := clampf(point.x, surface.left, surface.right)
		var cost := Vector2(projected_x, surface.top).distance_squared_to(point)
		if cost < best_cost or (is_equal_approx(cost, best_cost) and surface.id < best.id):
			best = surface
			best_cost = cost
	return best


static func _outgoing_transitions(
	navigation: AINavigationMap,
	source_id: String,
	invalid_edge_ids: Dictionary = {}
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for transition in navigation.transitions:
		if (
			transition.get("from", "") == source_id
			and transition.get("validated", false)
			and not invalid_edge_ids.has(String(transition.get("id", "")))
		):
			result.append(transition)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	return result


static func _resource_available(transition: Dictionary, options: Dictionary) -> bool:
	match String(transition.get("action", "")):
		"walk":
			return true
		"jump", "wall_jump":
			return bool(options.get("jump_available", true))
		"climb":
			return float(options.get("climb_stamina", 0.0)) >= float(transition.get("stamina_cost", INF))
		"dash":
			return bool(options.get("dash_available", false))
		"drop":
			return true
	return false


static func _transition_cost(transition: Dictionary, options: Dictionary, target: Vector2) -> float:
	var distance := maxf(float(transition.get("estimated_distance", 0.0)), 0.0)
	var cost := distance / _speed(options)
	match String(transition.get("action", "")):
		"jump", "wall_jump":
			cost += JUMP_COST_SECONDS
		"climb":
			cost += distance * CLIMB_COST_PER_PIXEL
		"dash":
			cost += DASH_COST_SECONDS
	cost += float(transition.get("base_cost", 0.0))
	var hazard_penalty := maxf(float(options.get("hazard_penalty", 0.0)), 0.0)
	for hazard in options.get("hazards", []):
		if not hazard.has("position"):
			continue
		var hazard_position: Vector2 = hazard.position
		var distance_to_hazard := target.distance_to(hazard_position)
		if distance_to_hazard < HAZARD_RADIUS:
			cost += hazard_penalty * (1.0 - distance_to_hazard / HAZARD_RADIUS)
	return cost


static func _route_result(
	start_surface: AINavigationSurface,
	target_surface: AINavigationSurface,
	surface_ids: Array[String],
	transitions: Array[Dictionary],
	cost: float,
	target: Vector2
) -> Dictionary:
	return {
		"reachable": true,
		"reason": "route_found",
		"start_surface_id": start_surface.id,
		"target_surface_id": target_surface.id,
		"surface_ids": surface_ids,
		"transitions": transitions,
		"cost_seconds": cost,
		"target": target,
	}


static func _unreachable(reason: String) -> Dictionary:
	return {"reachable": false, "reason": reason, "surface_ids": [], "transitions": [], "cost_seconds": INF}


static func _surface_point(surface: AINavigationSurface) -> Vector2:
	return Vector2((surface.left + surface.right) * 0.5, surface.top)


static func _distance_to_surface(surface: AINavigationSurface, target: Vector2) -> float:
	var projected := Vector2(clampf(target.x, surface.left, surface.right), surface.top)
	return projected.distance_to(target)


static func _speed(options: Dictionary) -> float:
	return maxf(float(options.get("max_speed", DEFAULT_SPEED)) * maxf(float(options.get("speed_multiplier", 1.0)), 0.1), 1.0)
