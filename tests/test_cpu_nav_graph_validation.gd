extends SceneTree

const GRAPH_GENERATOR := preload("res://src/managers/cpu_nav_graph_generator.gd")
const NAV_GRAPH_SCRIPT := preload("res://src/models/player/nav_graph.gd")
const OUTPUT_DIRECTORY := "res://data/nav_graphs/"


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	if not _test_schema_and_diagnostics():
		return
	var catalog := load("res://src/resources/arena_catalog.tres") as ArenaCatalog
	var arenas := catalog.get_valid_arenas()
	if not _expect(arenas.size() == 4, "Expected four catalog arenas to validate."):
		return
	var write_graphs := OS.get_cmdline_user_args().has("--write")
	if not write_graphs:
		if _validate_bundled_graphs(arenas):
			print("Versioned navigation bundles validate for all four arenas.")
			quit()
		return
	for arena_data: ArenaData in arenas:
		var result: Dictionary = await GRAPH_GENERATOR.generate_graph(self, arena_data)
		if not _expect(
			result.get("error", "").is_empty(),
			"Could not generate %s graph: %s" % [arena_data.id, result.get("error", "")]
		):
			return
		var graph_data: Dictionary = result.graph
		var graph := NAV_GRAPH_SCRIPT.new() as NavGraph
		if not _expect(
			graph.load_graph(graph_data, arena_data.id),
			"Generated %s graph is invalid: %s" % [arena_data.id, graph.last_error]
		):
			return
		var start_nodes: Array[int] = [
			graph.get_nearest_point_id(arena_data.player_1_spawn),
			graph.get_nearest_point_id(arena_data.player_2_spawn),
		]
		var diagnostics := graph.get_reachability_diagnostics(start_nodes)
		print(
			"%s: %d nodes, %d physically verified directed edges, isolated=%s, unreachable=%s."
			% [
				arena_data.id,
				graph.get_point_count(),
				graph.get_edge_count(),
				diagnostics.isolated_node_ids,
				diagnostics.unreachable_node_ids,
			]
		)
		if arena_data.id != "primary-flat" and not _expect(
			int(graph.get_edge_action_counts().get("DROP_THROUGH", 0)) > 0,
			"%s has one-way platforms but no verified drop-through edges." % arena_data.id
		):
			return
		if not _write_or_compare_graph(arena_data.id, graph_data, write_graphs):
			return
	print("Versioned graphs validated against real arena movement for all four arenas.")
	quit()


func _test_schema_and_diagnostics() -> bool:
	var sample := {
		"schema_version": NAV_GRAPH_SCRIPT.SCHEMA_VERSION,
		"level": "diagnostics-test",
		"nodes": [
			{"id": 1, "position": {"x": 0.0, "y": 0.0}, "kind": "support"},
			{"id": 2, "position": {"x": 1.0, "y": 0.0}, "kind": "support"},
			{"id": 3, "position": {"x": 2.0, "y": 0.0}, "kind": "support"},
			{"id": 4, "position": {"x": 3.0, "y": 0.0}, "kind": "support"},
			{"id": 5, "position": {"x": 4.0, "y": 0.0}, "kind": "support"},
		],
		"edges": [
			{"from": 1, "to": 2, "action": "WALK", "cost": 1.0},
			{"from": 2, "to": 3, "action": "FALL", "cost": 1.0},
			{"from": 3, "to": 4, "action": "DROP_THROUGH", "cost": 1.0},
			{"from": 4, "to": 5, "action": "WALL_JUMP", "cost": 1.0},
		],
	}
	var graph := NAV_GRAPH_SCRIPT.new() as NavGraph
	if not _expect(graph.load_graph(sample), "Current graph edge types failed schema validation."):
		return false
	var previous_schema := sample.duplicate(true)
	previous_schema.schema_version = NAV_GRAPH_SCRIPT.PREVIOUS_SCHEMA_VERSION
	if not _expect(
		graph.load_graph(previous_schema),
		"Previous schema version 3 graphs stopped loading."
	):
		return false
	var climb_graph := sample.duplicate(true)
	climb_graph.edges[0].action = "CLIMB"
	if not _expect(
		graph.load_graph(climb_graph),
		"Current schema rejected the CLIMB edge action."
	):
		return false
	var previous_climb_graph := climb_graph.duplicate(true)
	previous_climb_graph.schema_version = NAV_GRAPH_SCRIPT.PREVIOUS_SCHEMA_VERSION
	if not _expect(
		not graph.load_graph(previous_climb_graph)
		and graph.last_error.contains("unsupported action"),
		"Previous schema accepted a CLIMB action it cannot execute."
	):
		return false
	var invalid := sample.duplicate(true)
	invalid.edges[0].action = "DROP"
	if not _expect(
		not graph.load_graph(invalid) and graph.last_error.contains("unsupported action"),
		"An untyped edge was accepted by the current schema."
	):
		return false
	var disconnected := sample.duplicate(true)
	disconnected.edges = [
		{"from": 1, "to": 2, "action": "WALK", "cost": 1.0},
		{"from": 3, "to": 4, "action": "FALL", "cost": 1.0},
	]
	if not _expect(graph.load_graph(disconnected), "Diagnostics fixture did not load."):
		return false
	var diagnostics := graph.get_reachability_diagnostics([1])
	return _expect(
		diagnostics.isolated_node_ids == [5]
		and diagnostics.unreachable_node_ids == [3, 4, 5]
		and diagnostics.unreachable_components == [[3, 4], [5]],
		"Isolated or unreachable graph components were not reported."
	)


func _write_or_compare_graph(
	level_id: String,
	graph_data: Dictionary,
	write_graphs: bool
) -> bool:
	var path := OUTPUT_DIRECTORY + level_id + ".json"
	var graph_json := JSON.stringify(graph_data, "\t") + "\n"
	if write_graphs:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if not _expect(file != null, "Could not write generated graph: %s." % path):
			return false
		file.store_string(graph_json)
		file.close()
		return true
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return _expect(
		stored is Dictionary and JSON.stringify(stored) == JSON.stringify(graph_data),
		"Bundled %s graph is stale; run with --write to regenerate it." % level_id
	)


func _validate_bundled_graphs(arenas: Array[ArenaData]) -> bool:
	for arena_data: ArenaData in arenas:
		var path := OUTPUT_DIRECTORY + arena_data.id + ".json"
		var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not _expect(stored is Dictionary, "Bundled graph is invalid JSON: %s." % path):
			return false
		var graph := NAV_GRAPH_SCRIPT.new() as NavGraph
		if not _expect(
			graph.load_graph(stored, arena_data.id),
			"Bundled graph failed schema validation: %s." % graph.last_error
		):
			return false
		var diagnostics := graph.get_reachability_diagnostics([
			graph.get_nearest_point_id(arena_data.player_1_spawn),
			graph.get_nearest_point_id(arena_data.player_2_spawn),
		])
		var previous_from := -1
		var previous_to := -1
		for edge: Dictionary in stored.edges:
			var from_id := int(edge.from)
			var to_id := int(edge.to)
			if not _expect(
				from_id > previous_from or (from_id == previous_from and to_id > previous_to),
				"Bundled %s edges are not deterministically ordered." % arena_data.id
			):
				return false
			previous_from = from_id
			previous_to = to_id
		print(
			"%s: nodes=%d edges=%d isolated=%s unreachable=%s"
			% [
				arena_data.id,
				graph.get_point_count(),
				graph.get_edge_count(),
				diagnostics.isolated_node_ids,
				diagnostics.unreachable_node_ids,
			]
		)
		if arena_data.id != "primary-flat" and not _expect(
			int(graph.get_edge_action_counts().get("DROP_THROUGH", 0)) > 0,
			"%s has one-way platforms but no validated drop-through edges." % arena_data.id
		):
			return false
	return true
