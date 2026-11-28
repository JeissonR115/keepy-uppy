class_name CPUNavGraphNodeGenerator
extends RefCounted

const ARENA_SCENE := preload("res://src/scenes/levels/arena.tscn")
const MovementConstants = preload("res://src/models/player/player_movement_constants.gd")
const CLEARANCE_MARGIN := 0.15
const SUPPORT_NORMAL_Y := -0.7
const WALL_NORMAL_X := 0.7
const WALL_CONTACT_GAP := 0.25
const MAX_SURFACES_PER_COLUMN := 128


static func generate_nodes(tree: SceneTree, arena_data: ArenaData) -> Dictionary:
	if arena_data == null or not arena_data.has_valid_metadata():
		return {"nodes": [], "error": "Cannot generate nodes for an invalid arena."}
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE
	viewport.world_2d = World2D.new()
	viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(viewport)

	var arena := ARENA_SCENE.instantiate()
	arena.process_mode = Node.PROCESS_MODE_ALWAYS
	var scoreboard := arena.get_node_or_null("Scoreboard")
	if scoreboard != null:
		scoreboard.free()
	viewport.add_child(arena)
	await tree.process_frame

	var level_manager := arena.get_node("LevelManager") as LevelManager
	if not level_manager.select_arena(arena_data.id):
		await _dispose_probe(tree, viewport)
		return {
			"nodes": [],
			"error": "Could not load geometry for arena '%s'." % arena_data.id,
		}
	await tree.physics_frame

	var player := arena.get_node("Player1") as PlayerController
	var collision_shape := player.get_node("CollisionShape2D") as CollisionShape2D
	if collision_shape.shape == null:
		await _dispose_probe(tree, viewport)
		return {"nodes": [], "error": "Player collision shape is unavailable."}
	var footprint := collision_shape.shape.get_rect()
	var half_width := footprint.size.x * 0.5
	var bottom_offset := collision_shape.position.y + footprint.size.y * 0.5
	var bounds: Rect2 = arena_data.playable_bounds
	var left := bounds.position.x + half_width
	var right := bounds.end.x - half_width
	var spacing := maxf(footprint.size.x * 3.0, 12.0)
	var wall_spacing := maxf(footprint.size.y * 0.75, 8.0)
	var wall_probe_offset := maxf(footprint.size.x * 2.0, 12.0)
	var column_count := maxi(ceili((right - left) / spacing), 1)
	var wall_sample_top := bounds.position.y + footprint.size.y * 0.5
	var wall_sample_bottom := bounds.end.y - footprint.size.y * 0.5
	var wall_sample_count := maxi(
		ceili((wall_sample_bottom - wall_sample_top) / wall_spacing),
		1
	)
	var exclusions: Array[RID] = [
		player.get_rid(),
		(arena.get_node("Player2") as PlayerController).get_rid(),
		(arena.get_node("Balloon") as BalloonController).get_rid(),
	]
	var query_mask := player.collision_mask
	var space := viewport.world_2d.direct_space_state
	var positions: Array[Dictionary] = []
	var clearance_rejections := 0
	var clearance_checks := 0
	var support_samples := 0
	var wall_clearance_rejections := 0
	var wall_clearance_checks := 0
	var wall_contact_rejections := 0
	var wall_samples := 0

	for column_index in range(column_count + 1):
		var x := lerpf(left, right, float(column_index) / float(column_count))
		var surfaces := _surfaces_in_column(
			space, x, bounds, query_mask, exclusions
		)
		for surface: Dictionary in surfaces:
			support_samples += 1
			var standing_position := Vector2(x, float(surface.position.y) - bottom_offset)
			if not _inside_player_bounds(
				standing_position,
				bounds,
				half_width,
				footprint,
				collision_shape.position,
			):
				continue
			clearance_checks += 1
			if not _has_clearance(
				space,
				collision_shape,
				standing_position,
				query_mask,
				exclusions,
			):
				clearance_rejections += 1
				continue
			if not _contains_position(positions, standing_position):
				positions.append({
					"position": standing_position,
					"one_way": bool(surface.one_way),
					"kind": "support",
				})

	for sample_index in range(wall_sample_count + 1):
		var y := lerpf(
			wall_sample_top,
			wall_sample_bottom,
			float(sample_index) / float(wall_sample_count)
		)
		var wall_surfaces := _walls_at_height(
			space, y, bounds, query_mask, exclusions, wall_probe_offset
		)
		for wall: Dictionary in wall_surfaces:
			wall_samples += 1
			var normal: Vector2 = wall.normal
			var wall_position := Vector2(
				float(wall.position.x)
					+ normal.x * (half_width + WALL_CONTACT_GAP)
					- collision_shape.position.x,
				y - collision_shape.position.y
			)
			if not _inside_player_bounds(
				wall_position,
				bounds,
				half_width,
				footprint,
				collision_shape.position,
			):
				continue
			wall_clearance_checks += 1
			if not _has_clearance(
				space,
				collision_shape,
				wall_position,
				query_mask,
				exclusions,
			):
				wall_clearance_rejections += 1
				continue
			var wall_side := "left" if normal.x < 0.0 else "right"
			if not _has_wall_contact(player, wall_position, wall_side):
				wall_contact_rejections += 1
				continue
			if not _contains_position(positions, wall_position, "wall_contact", wall_side):
				positions.append({
					"position": wall_position,
					"one_way": false,
					"kind": "wall_contact",
					"wall_side": wall_side,
				})

	await _dispose_probe(tree, viewport)
	positions.sort_custom(_position_precedes)
	var nodes: Array[Dictionary] = []
	for index in range(positions.size()):
		var position: Vector2 = positions[index].position
		var node := {
			"id": index + 1,
			"position": {"x": position.x, "y": position.y},
			"one_way": positions[index].one_way,
			"kind": positions[index].kind,
		}
		if positions[index].kind == "wall_contact":
			node["wall_side"] = positions[index].wall_side
		nodes.append(node)
	return {
		"level": arena_data.id,
		"nodes": nodes,
		"support_samples": support_samples,
		"clearance_checks": clearance_checks,
		"clearance_rejections": clearance_rejections,
		"wall_samples": wall_samples,
		"wall_clearance_checks": wall_clearance_checks,
		"wall_clearance_rejections": wall_clearance_rejections,
		"wall_contact_rejections": wall_contact_rejections,
		"error": "",
	}


static func _surfaces_in_column(
	space: PhysicsDirectSpaceState2D,
	x: float,
	bounds: Rect2,
	collision_mask: int,
	exclusions: Array[RID],
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ray_start_y := bounds.position.y
	for _surface_index in range(MAX_SURFACES_PER_COLUMN):
		if ray_start_y >= bounds.end.y:
			break
		var query := PhysicsRayQueryParameters2D.create(
			Vector2(x, ray_start_y),
			Vector2(x, bounds.end.y),
			collision_mask,
			exclusions,
		)
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		var hit_position: Vector2 = hit["position"]
		var normal: Vector2 = hit["normal"]
		if normal.y <= SUPPORT_NORMAL_Y:
			var collider: Variant = hit.get("collider")
			result.append({
				"position": hit_position,
				"normal": normal,
				"one_way": collider is Node and collider.is_in_group("one_way_platform"),
			})
		var next_y := hit_position.y + 0.25
		if next_y <= ray_start_y:
			break
		ray_start_y = next_y
	return result


static func _walls_at_height(
	space: PhysicsDirectSpaceState2D,
	y: float,
	bounds: Rect2,
	collision_mask: int,
	exclusions: Array[RID],
	left_probe_offset: float,
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var boundary_queries := [
		[
			Vector2(bounds.position.x + left_probe_offset, y),
			Vector2(bounds.position.x, y),
		],
		[
			Vector2(bounds.end.x - left_probe_offset, y),
			Vector2(bounds.end.x, y),
		],
	]
	for boundary_query_points: Array in boundary_queries:
		var boundary_query := PhysicsRayQueryParameters2D.create(
			boundary_query_points[0],
			boundary_query_points[1],
			collision_mask,
			exclusions,
		)
		boundary_query.collide_with_areas = false
		var boundary_hit := space.intersect_ray(boundary_query)
		if (
			not boundary_hit.is_empty()
			and absf(Vector2(boundary_hit["normal"]).x) >= WALL_NORMAL_X
		):
			result.append({
				"position": boundary_hit["position"],
				"normal": boundary_hit["normal"],
			})
	var scan_directions: Array[Array] = [
		[Vector2(bounds.position.x, y), Vector2(bounds.end.x, y)],
		[Vector2(bounds.end.x, y), Vector2(bounds.position.x, y)],
	]
	for scan_points: Array in scan_directions:
		var ray_start: Vector2 = scan_points[0]
		var ray_end: Vector2 = scan_points[1]
		for _surface_index in range(MAX_SURFACES_PER_COLUMN):
			if (
				ray_end.x >= ray_start.x
				and ray_start.x >= bounds.end.x
			) or (
				ray_end.x < ray_start.x
				and ray_start.x <= bounds.position.x
			):
				break
			var query := PhysicsRayQueryParameters2D.create(
				ray_start,
				ray_end,
				collision_mask,
				exclusions,
			)
			query.collide_with_areas = false
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			var hit_position: Vector2 = hit["position"]
			var normal: Vector2 = hit["normal"]
			if absf(normal.x) >= WALL_NORMAL_X:
				result.append({"position": hit_position, "normal": normal})
			var next_x := hit_position.x + (0.25 if ray_end.x > ray_start.x else -0.25)
			if (
				(ray_end.x > ray_start.x and next_x <= ray_start.x)
				or (ray_end.x < ray_start.x and next_x >= ray_start.x)
			):
				break
			ray_start.x = next_x
	return result


static func _inside_player_bounds(
	position: Vector2,
	bounds: Rect2,
	half_width: float,
	footprint: Rect2,
	shape_offset: Vector2,
) -> bool:
	var half_height := footprint.size.y * 0.5
	return (
		position.x + shape_offset.x - half_width >= bounds.position.x
		and position.x + shape_offset.x + half_width <= bounds.end.x
		and position.y + shape_offset.y - half_height >= bounds.position.y
		and position.y + shape_offset.y + half_height <= bounds.end.y
	)


static func _has_clearance(
	space: PhysicsDirectSpaceState2D,
	collision_shape: CollisionShape2D,
	position: Vector2,
	collision_mask: int,
	exclusions: Array[RID],
) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision_shape.shape
	query.transform = Transform2D(
		collision_shape.global_rotation,
		position + collision_shape.position + Vector2.UP * CLEARANCE_MARGIN,
	)
	query.collision_mask = collision_mask
	query.exclude = exclusions
	query.margin = 0.0
	return space.intersect_shape(query, 1).is_empty()


static func _has_wall_contact(
	player: PlayerController,
	position: Vector2,
	wall_side: String
) -> bool:
	var original_transform := player.global_transform
	player.global_position = position
	var expected_direction := -1.0 if wall_side == "left" else 1.0
	var actual_direction := player._wall_direction_within(MovementConstants.WALL_CHECK_DIST)
	player.global_transform = original_transform
	return actual_direction == expected_direction


static func _contains_position(
	positions: Array[Dictionary],
	candidate: Vector2,
	kind: String = "support",
	wall_side: String = "",
) -> bool:
	for existing: Dictionary in positions:
		if (
			existing.kind == kind
			and str(existing.get("wall_side", "")) == wall_side
			and Vector2(existing.position).distance_squared_to(candidate) <= 0.01
		):
			return true
	return false


static func _position_precedes(left: Dictionary, right: Dictionary) -> bool:
	var left_position: Vector2 = left.position
	var right_position: Vector2 = right.position
	return left_position.x < right_position.x or (
		is_equal_approx(left_position.x, right_position.x)
		and (
			left_position.y < right_position.y
			or (
				is_equal_approx(left_position.y, right_position.y)
				and (
					str(left.kind) < str(right.kind)
					or (
						left.kind == right.kind
						and str(left.get("wall_side", "")) < str(right.get("wall_side", ""))
					)
				)
			)
		)
	)


static func _dispose_probe(tree: SceneTree, viewport: SubViewport) -> void:
	viewport.queue_free()
	await tree.process_frame
