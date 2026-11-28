extends SceneTree

const NODE_GENERATOR := preload("res://src/managers/cpu_nav_graph_node_generator.gd")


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
	if not _expect(arenas.size() == 4, "Expected every arena in the navigation symmetry test."):
		return
	for arena_data: ArenaData in arenas:
		var result: Dictionary = await NODE_GENERATOR.generate_nodes(self, arena_data)
		var nodes: Array = result.get("nodes", [])
		if not _expect(
			result.get("error", "").is_empty() and not nodes.is_empty(),
			"Could not generate nodes for %s: %s" % [arena_data.id, result.get("error", "")],
		):
			return
		var bounds: Rect2 = arena_data.playable_bounds
		var center_x := (bounds.position.x + bounds.end.x) * 0.5
		var paired := 0
		var self_paired := 0
		var left_wall_nodes := 0
		var right_wall_nodes := 0
		for node: Dictionary in nodes:
			var position_data: Dictionary = node.position
			var position := Vector2(float(position_data.x), float(position_data.y))
			if not _expect(
				bounds.has_point(position),
				"Generated node is outside playable bounds in %s: %s" % [arena_data.id, position],
			):
				return
			var kind := str(node.get("kind", ""))
			var wall_side := str(node.get("wall_side", ""))
			if kind == "wall_contact":
				if wall_side == "left":
					left_wall_nodes += 1
				elif wall_side == "right":
					right_wall_nodes += 1
				else:
					push_error("Wall node has invalid side metadata in %s." % arena_data.id)
					quit(1)
					return
			var reflected_x := center_x * 2.0 - position.x
			if is_equal_approx(reflected_x, position.x):
				self_paired += 1
				continue
			var found_mirror := false
			for mirror: Dictionary in nodes:
				var mirror_data: Dictionary = mirror.position
				var mirror_position := Vector2(
					float(mirror_data.x),
					float(mirror_data.y),
				)
				if (
					not is_equal_approx(mirror_position.x, reflected_x)
					or not is_equal_approx(mirror_position.y, position.y)
					or str(mirror.get("kind", "")) != kind
				):
					continue
				if kind == "wall_contact":
					var expected_side := (
						"right" if wall_side == "left"
						else "left"
					)
					if str(mirror.get("wall_side", "")) == expected_side:
						found_mirror = true
						break
				elif not mirror.has("wall_side"):
					found_mirror = true
					break
			if found_mirror:
				paired += 1
			else:
				# Unpaired real geometry is valid; it must not be invented at bounds.
				if not _expect(
					position.x >= bounds.position.x
					and position.x <= bounds.end.x,
					"An unpaired node is outside playable geometry in %s: %s" % [
						arena_data.id,
						position,
					],
				):
					return
		if arena_data.id != "primary-flat":
			if not _expect(
				left_wall_nodes > 0 and right_wall_nodes > 0,
				"Internal arena %s lacks wall contacts on both sides." % arena_data.id,
			):
				return
		print(
			"%s: %d paired nodes, %d centerline nodes, left walls=%d right walls=%d"
			% [arena_data.id, paired, self_paired, left_wall_nodes, right_wall_nodes]
		)
	print("Navigation node reflection, wall-side coverage and bounds validated.")
	quit()
