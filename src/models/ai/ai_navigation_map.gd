class_name AINavigationMap
extends RefCounted

const MERGE_EPSILON := 0.25
const HORIZONTAL_EPSILON := 0.05

var arena_id: String = ""
var available: bool = false
var surfaces: Array[AINavigationSurface] = []
var transitions: Array[Dictionary] = []
var climbable_walls: Array[Rect2] = []
var hazards: Array[Dictionary] = []
var extraction_errors: PackedStringArray = PackedStringArray()


static func build(arena: ArenaData) -> AINavigationMap:
	var result := AINavigationMap.new()
	if arena == null or not arena.has_valid_metadata():
		result.extraction_errors.append("invalid_arena")
		return result
	result.arena_id = arena.id
	var root := arena.map_scene.instantiate()
	if root == null:
		result.extraction_errors.append("scene_instantiate_failed")
		return result
	var raw_edges: Array[Dictionary] = []
	result._collect_geometry(root, root, raw_edges, result)
	root.free()
	if raw_edges.is_empty():
		result.extraction_errors.append("no_support_edges_found")
		return result
	result._merge_support_edges(raw_edges)
	result._sort_and_identify()
	result._build_proven_walk_links()
	result._build_movement_candidates()
	result.available = not result.surfaces.is_empty()
	return result


func find_surface_at(position: Vector2, max_vertical_distance: float = 18.0) -> AINavigationSurface:
	var best: AINavigationSurface
	var best_distance := max_vertical_distance
	for surface in surfaces:
		if not surface.contains_x(position.x, 1.0):
			continue
		var distance := absf(surface.top - position.y)
		if distance < best_distance:
			best = surface
			best_distance = distance
	return best


func get_surface_by_id(surface_id: String) -> AINavigationSurface:
	for surface in surfaces:
		if surface.id == surface_id:
			return surface
	return null


func _collect_geometry(
	node: Node,
	map_root: Node,
	raw_edges: Array[Dictionary],
	result: AINavigationMap
) -> void:
	if node is TileMapLayer:
		_collect_tile_layer(node as TileMapLayer, map_root, raw_edges, result)
	elif node is CollisionShape2D:
		_collect_collision_shape(node as CollisionShape2D, map_root, raw_edges, result)
	if node is Area2D:
		var area := node as Area2D
		if area.is_in_group("spike_hazard") or area.is_in_group("fan_current"):
			var hazard_role := "spike" if area.is_in_group("spike_hazard") else "wind"
			result.hazards.append({"role": hazard_role, "position": _to_map_local(map_root, area.global_position)})
	for child in node.get_children():
		_collect_geometry(child, map_root, raw_edges, result)


func _collect_tile_layer(
	layer: TileMapLayer,
	map_root: Node,
	raw_edges: Array[Dictionary],
	result: AINavigationMap
) -> void:
	var tileset := layer.tile_set
	if tileset == null:
		result.extraction_errors.append("tile_layer_without_tileset:%s" % layer.name)
		return
	var climbable := layer.is_in_group("climbable_wall")
	var forced_one_way := layer.is_in_group("one_way_platform")
	for cell in layer.get_used_cells():
		var tile_data := layer.get_cell_tile_data(cell)
		if tile_data == null:
			continue
		for physics_layer in tileset.get_physics_layers_count():
			for polygon_index in tile_data.get_collision_polygons_count(physics_layer):
				var points := tile_data.get_collision_polygon_points(physics_layer, polygon_index)
				if points.size() < 3:
					continue
				var global_points: Array[Vector2] = []
				for point in points:
					global_points.append(layer.to_global(layer.map_to_local(cell) + point))
				var local_points: Array[Vector2] = []
				for point in global_points:
					local_points.append(_to_map_local(map_root, point))
				var one_way := forced_one_way or tile_data.is_collision_polygon_one_way(physics_layer, polygon_index)
				var role := AINavigationSurface.Role.ONE_WAY if one_way else AINavigationSurface.Role.SOLID
				_collect_polygon_edges(local_points, role, raw_edges, result, climbable)


func _collect_collision_shape(
	collision: CollisionShape2D,
	map_root: Node,
	raw_edges: Array[Dictionary],
	result: AINavigationMap
) -> void:
	var body := collision.get_parent()
	if body is CollisionObject2D and (body as CollisionObject2D).collision_layer == 0:
		return
	var shape := collision.shape
	if shape is RectangleShape2D:
		var half := (shape as RectangleShape2D).size * 0.5
		var corners := PackedVector2Array(
			[Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]
		)
		var points: Array[Vector2] = []
		for point in corners:
			points.append(_to_map_local(map_root, collision.to_global(point)))
		var is_climbable := body != null and body.is_in_group("climbable_wall")
		_collect_polygon_edges(
			points,
			AINavigationSurface.Role.SOLID,
			raw_edges,
			result,
			is_climbable
		)
		if is_climbable:
			result.climbable_walls.append(Rect2(points[0], points[2] - points[0]).abs())
	elif shape != null:
		result.extraction_errors.append("unsupported_collision_shape:%s:%s" % [collision.get_path(), shape.get_class()])


func _collect_polygon_edges(
	points: Array[Vector2],
	role: AINavigationSurface.Role,
	raw_edges: Array[Dictionary],
	result: AINavigationMap,
	is_climbable: bool = false
) -> void:
	for index in points.size():
		var a := points[index]
		var b := points[(index + 1) % points.size()]
		if not is_climbable and absf(a.y - b.y) <= HORIZONTAL_EPSILON and b.x > a.x + HORIZONTAL_EPSILON:
			raw_edges.append({"left": minf(a.x, b.x), "right": maxf(a.x, b.x), "top": (a.y + b.y) * 0.5, "role": role})
		elif is_climbable and absf(a.x - b.x) <= HORIZONTAL_EPSILON:
			result.climbable_walls.append(Rect2(Vector2(a.x, minf(a.y, b.y)), Vector2(0.0, absf(a.y - b.y))))


func _merge_support_edges(raw_edges: Array[Dictionary]) -> void:
	raw_edges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(a.top, b.top):
			return a.top < b.top
		if a.role != b.role:
			return a.role < b.role
		return a.left < b.left
	)
	var merged: Array[Dictionary] = []
	for edge in raw_edges:
		var joined := false
		if not merged.is_empty():
			var previous: Dictionary = merged.back()
			if previous.role == edge.role and absf(previous.top - edge.top) <= MERGE_EPSILON and edge.left <= previous.right + MERGE_EPSILON:
				previous.right = maxf(previous.right, edge.right)
				joined = true
		if not joined:
			merged.append(edge.duplicate())
	for edge in merged:
		surfaces.append(AINavigationSurface.new("", edge.role, edge.left, edge.right, edge.top))


func _sort_and_identify() -> void:
	surfaces.sort_custom(func(a: AINavigationSurface, b: AINavigationSurface) -> bool:
		if not is_equal_approx(a.top, b.top):
			return a.top < b.top
		if not is_equal_approx(a.left, b.left):
			return a.left < b.left
		return a.role < b.role
	)
	var role_indices: Dictionary = {}
	for surface in surfaces:
		var role_name: String = AINavigationSurface.Role.keys()[surface.role].to_lower()
		var index: int = role_indices.get(role_name, 0)
		surface.id = "%s:%s:%03d" % [arena_id, role_name, index]
		role_indices[role_name] = index + 1


func _build_proven_walk_links() -> void:
	for first_index in surfaces.size():
		var first := surfaces[first_index]
		for second_index in range(first_index + 1, surfaces.size()):
			var second := surfaces[second_index]
			if absf(first.top - second.top) > MERGE_EPSILON:
				continue
			if absf(first.right - second.left) <= MERGE_EPSILON:
				transitions.append(_walk_transition(first, second))
			elif absf(second.right - first.left) <= MERGE_EPSILON:
				transitions.append(_walk_transition(second, first))


func _walk_transition(source: AINavigationSurface, destination: AINavigationSurface) -> Dictionary:
	return {
		"id": "%s->%s:walk" % [source.id, destination.id],
		"from": source.id,
		"to": destination.id,
		"action": "walk",
		"validated": true,
		"estimated_distance": 0.0,
	}


func _build_movement_candidates() -> void:
	var existing: Dictionary = {}
	for transition in transitions:
		existing[transition.id] = true
	for source in surfaces:
		for destination in surfaces:
			if source == destination or absf(source.top - destination.top) <= MERGE_EPSILON:
				continue
			var overlap_left := maxf(source.left, destination.left)
			var overlap_right := minf(source.right, destination.right)
			if overlap_right <= overlap_left:
				continue
			var vertical_delta := destination.top - source.top
			var action := ""
			var stamina_cost := 0.0
			if vertical_delta < 0.0 and vertical_delta >= -52.0:
				action = "jump"
			elif vertical_delta > 0.0 and source.role == AINavigationSurface.Role.ONE_WAY and vertical_delta <= 100.0:
				action = "drop"
			else:
				stamina_cost = absf(vertical_delta)
				if _climb_wall_connects(source, destination) and stamina_cost <= 110.0:
					action = "climb"
			if action.is_empty():
				continue
			var transition_id := "%s->%s:%s" % [source.id, destination.id, action]
			if existing.has(transition_id):
				continue
			transitions.append({
				"id": transition_id,
				"from": source.id,
				"to": destination.id,
				"action": action,
				"validated": true,
				"estimated_distance": absf(vertical_delta),
				"stamina_cost": stamina_cost,
				"validation": "controller_capability_envelope",
			})
			existing[transition_id] = true


func _climb_wall_connects(source: AINavigationSurface, destination: AINavigationSurface) -> bool:
	var low_y := minf(source.top, destination.top)
	var high_y := maxf(source.top, destination.top)
	for wall in climbable_walls:
		var wall_top := wall.position.y
		var wall_bottom := wall.position.y + wall.size.y
		if wall_top > low_y + 8.0 or wall_bottom < high_y - 8.0:
			continue
		var wall_x := wall.position.x
		if absf(wall_x - source.left) <= 8.0 or absf(wall_x - source.right) <= 8.0:
			if absf(wall_x - destination.left) <= 8.0 or absf(wall_x - destination.right) <= 8.0:
				return true
	return false


func _to_map_local(map_root: Node, global_position: Vector2) -> Vector2:
	if map_root is Node2D:
		return (map_root as Node2D).to_local(global_position)
	return global_position
