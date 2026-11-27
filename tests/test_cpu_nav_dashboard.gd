extends SceneTree

const NAV_GRAPH := preload("res://src/models/player/nav_graph.gd")
const NAV_GRAPH_OVERLAY := preload("res://src/models/player/nav_graph_overlay.gd")
const CPU_DEBUG_PANEL := preload("res://src/scenes/ui/debug/cpu_debug_panel.gd")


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
	if not _expect(arenas.size() == 4, "Expected four arenas in the navigation dashboard."):
		return
	for arena_data: ArenaData in arenas:
		var path := "res://data/nav_graphs/%s.json" % arena_data.id
		var graph_data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var graph := NAV_GRAPH.new() as NavGraph
		if not _expect(
			graph_data is Dictionary and graph.load_graph(graph_data, arena_data.id),
			"Could not load %s graph for the dashboard: %s." % [arena_data.id, graph.last_error]
		):
			return
		var overlay := NAV_GRAPH_OVERLAY.new() as NavGraphOverlay
		root.add_child(overlay)
		var panel := CPU_DEBUG_PANEL.new() as CPUDebugPanel
		root.add_child(panel)
		await process_frame
		overlay.set_graph(graph)
		panel.set_graph_summary(graph, arena_data)
		var counts := graph.get_edge_action_counts()
		var action_total := 0
		for count: int in counts.values():
			action_total += count
		var diagnostics := graph.get_reachability_diagnostics([
			graph.get_nearest_point_id(arena_data.player_1_spawn),
			graph.get_nearest_point_id(arena_data.player_2_spawn),
		])
		if not _expect(
			overlay.visible
			and overlay.graph == graph
			and panel.options_panel.position.y + panel.options_panel.size.y
			<= root.get_visible_rect().size.y
			and action_total == graph.get_edge_count()
			and panel.graph_label.text
			== "GRAPH %s N:%d E:%d" % [
				arena_data.id,
				graph.get_point_count(),
				graph.get_edge_count(),
			]
			and panel.graph_diagnostics_label.text
			== "ISO%s UNR%s" % [
				str(diagnostics.isolated_node_ids),
				str(diagnostics.unreachable_node_ids),
			],
			"Dashboard counts or reachability diagnostics are wrong for %s." % arena_data.id
		):
			return
		if not _expect(
			panel.graph_actions_label.text
			== "W%d J%d D%d F%d DR%d WJ%d C%d" % [
				int(counts.get("WALK", 0)),
				int(counts.get("JUMP", 0)),
				int(counts.get("DASH", 0)),
				int(counts.get("FALL", 0)),
				int(counts.get("DROP_THROUGH", 0)),
				int(counts.get("WALL_JUMP", 0)),
				int(counts.get("CLIMB", 0)),
			],
			"Dashboard movement counts are wrong for %s." % arena_data.id
		):
			return
		if not _check_edge_colors(graph, overlay, arena_data.id):
			return
		print(
			"%s: %d nodes, %d edges, actions=%s, isolated=%s, unreachable=%s."
			% [
				arena_data.id,
				graph.get_point_count(),
				graph.get_edge_count(),
				counts,
				diagnostics.isolated_node_ids,
				diagnostics.unreachable_node_ids,
			]
		)
		overlay.queue_free()
		panel.queue_free()
		await process_frame
	print("Navigation dashboard summaries and edge visualization verified for all arenas.")
	quit()


func _check_edge_colors(graph: NavGraph, overlay: NavGraphOverlay, level_id: String) -> bool:
	var colors_by_action: Dictionary = {}
	for from_id: int in graph.get_point_ids():
		for to_id: int in graph.get_point_connections(from_id):
			var action := graph.get_edge_action(from_id, to_id)
			var color: Color = overlay._edge_color(from_id, to_id)
			if colors_by_action.has(action) and colors_by_action[action] != color:
				return _expect(false, "%s edges use inconsistent colors for %s." % [level_id, action])
			for previous_action: String in colors_by_action:
				if previous_action != action and colors_by_action[previous_action] == color:
					return _expect(
						false,
						"%s navigation colors do not distinguish %s and %s."
						% [level_id, previous_action, action]
					)
			colors_by_action[action] = color
	return _expect(not colors_by_action.is_empty(), "%s graph has no visible edge types." % level_id)
