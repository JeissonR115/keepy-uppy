extends SceneTree

const NAV_GRAPH := preload("res://src/models/player/nav_graph.gd")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var graph := NAV_GRAPH.new()
	var valid_graph := {
		"schema_version": 3,
		"level": "classic",
		"nodes": [
			{"id": 1, "position": {"x": 0.0, "y": 0.0}, "kind": "support"},
			{"id": 2, "position": {"x": 1.0, "y": 0.0}, "kind": "support"},
			{
				"id": 3,
				"position": {"x": 0.0, "y": 2.0},
				"kind": "wall_contact",
				"wall_side": "left",
			},
			{"id": 4, "position": {"x": 2.0, "y": 0.0}, "kind": "support"},
		],
		"edges": [
			{"from": 1, "to": 4, "action": "WALK", "cost": 10.0},
			{"from": 1, "to": 2, "action": "JUMP", "cost": 1.0},
			{"from": 2, "to": 4, "action": "DASH", "cost": 1.0},
			{"from": 1, "to": 3, "action": "WALK", "cost": 1.0, "bidirectional": true},
			{"from": 3, "to": 4, "action": "WALL_JUMP", "cost": 5.0},
		],
	}
	if not _expect(graph.load_graph(valid_graph, "classic"), "Valid graph did not load."):
		return
	if not _expect(
		graph.get_node_kind(3) == "wall_contact"
		and graph.get_wall_side(3) == "left"
		and graph.get_node_kind(1) == "support",
		"Graph did not preserve wall node kind or orientation metadata."
	):
		return
	var path: PackedInt64Array = graph.get_id_path(1, 4)
	if not _expect(
		path == PackedInt64Array([1, 2, 4])
		and graph.get_edge_action(1, 2) == "JUMP"
		and graph.get_edge_action(2, 4) == "DASH"
		and is_equal_approx(graph.get_edge_cost(1, 2), 1.0),
		"Graph routing did not respect weighted edges or action metadata."
	):
		return
	if not _expect(
		graph.get_id_path(4, 1).is_empty()
		and graph.get_edge_action(3, 1) == "WALK"
		and graph.get_edge_count() == 6,
		"Graph did not preserve directed and bidirectional connections."
	):
		return

	var invalid_graph := valid_graph.duplicate(true)
	invalid_graph["edges"][0]["to"] = 999
	if not _expect(
		not graph.load_graph(invalid_graph, "classic")
		and not graph.last_error.is_empty()
		and graph.get_id_path(1, 4) == PackedInt64Array([1, 2, 4])
		and graph.level_id == "classic",
		"Invalid graph load replaced the active graph or omitted its error."
	):
		return
	if not _expect(
		not graph.load_graph(valid_graph, "sky-towers")
		and graph.get_id_path(1, 4) == PackedInt64Array([1, 2, 4]),
		"Level mismatch replaced the active graph."
	):
		return
	var invalid_wall_node := valid_graph.duplicate(true)
	invalid_wall_node["nodes"][2]["wall_side"] = "above"
	if not _expect(
		not graph.load_graph(invalid_wall_node, "classic")
		and graph.get_wall_side(3) == "left",
		"Invalid wall metadata replaced the active graph or omitted its error."
	):
		return
	var missing_node_kind := valid_graph.duplicate(true)
	missing_node_kind["nodes"][2].erase("kind")
	if not _expect(
		not graph.load_graph(missing_node_kind, "classic")
		and graph.get_node_kind(3) == "wall_contact",
		"Schema v3 accepted a node with missing kind metadata."
	):
		return
	var legacy_graph := valid_graph.duplicate(true)
	legacy_graph["schema_version"] = NAV_GRAPH.LEGACY_SCHEMA_VERSION
	legacy_graph["nodes"][2].erase("kind")
	legacy_graph["nodes"][2].erase("wall_side")
	if not _expect(
		graph.load_graph(legacy_graph, "classic")
		and graph.get_node_kind(3) == "support"
		and graph.get_wall_side(3).is_empty(),
		"Legacy graphs did not load with support-node defaults."
	):
		return
	print("NavGraph validates schema v3 wall metadata, legacy graphs, weighted routes, and direction.")
	quit()
