extends SceneTree

const GENERATOR := preload("res://src/managers/cpu_nav_graph_node_generator.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var catalog := load("res://src/resources/arena_catalog.tres") as ArenaCatalog
	var arenas := catalog.get_valid_arenas()
	if not _expect(arenas.size() == 4, "Expected every arena in the navigation generation test."):
		return
	for arena_data: ArenaData in arenas:
		var result: Dictionary = await GENERATOR.generate_nodes(self, arena_data)
		var nodes: Array = result.get("nodes", [])
		if not _expect(
			result.get("level") == arena_data.id
			and str(result.get("error", "")).is_empty()
			and not nodes.is_empty(),
			"Could not derive support nodes for %s: %s" % [
				arena_data.id,
				result.get("error", "no nodes found"),
			],
		):
			return
		var ids: Dictionary = {}
		var positions: Dictionary = {}
		var support_count := 0
		var wall_count := 0
		var left_boundary_node := false
		var right_boundary_node := false
		for node: Dictionary in nodes:
			var node_id := int(node["id"])
			var position_data: Dictionary = node["position"]
			var position := Vector2(float(position_data["x"]), float(position_data["y"]))
			var kind := str(node.get("kind", ""))
			var wall_side := str(node.get("wall_side", ""))
			if not _expect(
				not ids.has(node_id)
				and not positions.has("%s:%s:%s" % [position, kind, wall_side])
				and kind in ["support", "wall_contact"],
				"Generated node ids, kinds, or positions are invalid in %s." % arena_data.id,
			):
				return
			if kind == "wall_contact":
				wall_count += 1
				left_boundary_node = (
					left_boundary_node
					or position.x <= arena_data.playable_bounds.position.x + 20.0
				)
				right_boundary_node = (
					right_boundary_node
					or position.x >= arena_data.playable_bounds.end.x - 20.0
				)
				if not _expect(
					wall_side in ["left", "right"],
					"Wall node %d has no valid side in %s." % [node_id, arena_data.id],
				):
					return
			else:
				support_count += 1
				if not _expect(
					not node.has("wall_side"),
					"Support node %d has wall metadata in %s." % [node_id, arena_data.id],
				):
					return
			ids[node_id] = true
			positions["%s:%s:%s" % [position, kind, wall_side]] = true
		if not _expect(
			support_count > 0
			and wall_count > 0
			and left_boundary_node
			and right_boundary_node
			and int(result.get("support_samples", 0)) >= support_count
			and int(result.get("clearance_checks", 0)) >= support_count
			and int(result.get("wall_samples", 0)) >= wall_count
			and int(result.get("wall_clearance_checks", 0)) >= wall_count,
			"Support or boundary wall nodes failed geometry checks in %s: supports=%d walls=%d left=%s right=%s wall_samples=%d clearances=%d."
			% [
				arena_data.id,
				support_count,
				wall_count,
				left_boundary_node,
				right_boundary_node,
				int(result.get("wall_samples", 0)),
				int(result.get("wall_clearance_checks", 0)),
			],
		):
			return
		if arena_data.id != "primary-flat" and not _expect(
			int(result.get("clearance_rejections", 0)) > 0,
			"Wall/obstacle candidates were not rejected for %s." % arena_data.id,
		):
			return
		var repeated_result: Dictionary = await GENERATOR.generate_nodes(self, arena_data)
		if not _expect(
			JSON.stringify(repeated_result.get("nodes", []))
			== JSON.stringify(nodes),
			"Node generation is not deterministic for %s." % arena_data.id,
		):
			return
		print(
			"%s: %d support nodes, %d wall nodes; %d obstructed candidates rejected."
			% [
				arena_data.id,
				support_count,
				wall_count,
				int(result.get("clearance_rejections", 0))
					+ int(result.get("wall_clearance_rejections", 0)),
			]
		)
	print("Geometry-derived support and wall nodes generated deterministically for all arenas.")
	quit()
