extends SceneTree

const MOVEMENT_PROBE := preload("res://src/managers/cpu_movement_probe.gd")
const NODE_GENERATOR := preload("res://src/managers/cpu_nav_graph_node_generator.gd")

var arena_data: ArenaData = load("res://src/resources/arenas/classic.tres")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var walk := await _probe("walk", Vector2(160.0, 152.0), Vector2(190.0, 152.0))
	if not _expect(
		walk.get("action_started") and walk.get("landed") and walk.get("target_reached"),
		"Walking probe did not reach its supported target: %s." % walk
	):
		return
	var jump := await _probe("jump", Vector2(160.0, 152.0))
	if not _expect(
		jump.get("action_started") and jump.get("landed"),
		"Jumping probe did not return to a support surface: %s." % jump
	):
		return
	var dash := await _probe(
		"dash", Vector2(80.0, 152.0), Vector2(159.0, 152.0), {"direction": Vector2.RIGHT}
	)
	if not _expect(
		dash.get("action_started") and dash.get("landed") and dash.get("target_reached"),
		"Dash probe did not reach its supported target: %s." % dash
	):
		return
	var fall := await _probe("fall", Vector2(104.0, 130.0), Vector2(128.0, 152.0))
	if not _expect(
		fall.get("action_started") and fall.get("landed") and fall.get("target_reached"),
		"Fall probe did not reach its supported target: %s." % fall
	):
		return
	var drop := await _probe(
		"drop_through", Vector2(88.0, 110.0), Vector2(88.0, 152.0)
	)
	if not _expect(
		drop.get("action_started") and drop.get("landed") and drop.get("target_reached"),
		"Down+jump did not drop through the one-way platform: %s." % drop
	):
		return
	var wall_jump := await _probe(
		"wall_jump",
		Vector2(69.0, 100.0),
		Vector2(98.0, 104.0),
		{
			"start_kind": "wall_contact",
			"start_wall_side": "right",
			"target_kind": "support",
		}
	)
	if not _expect(
		wall_jump.get("action_started")
		and wall_jump.get("landed")
		and wall_jump.get("target_reached"),
		"Wall-jump probe did not reach its supported target: %s." % wall_jump
	):
		return
	var node_result: Dictionary = await NODE_GENERATOR.generate_nodes(self, arena_data)
	var nodes: Array = node_result.get("nodes", [])
	var wall_node: Dictionary = {}
	for node: Dictionary in nodes:
		if node.get("kind") == "wall_contact":
			wall_node = node
			break
	if not _expect(not wall_node.is_empty(), "No generated wall-contact anchor was available."):
		return
	var wall_target_data: Dictionary = wall_node["position"]
	var wall_target := Vector2(float(wall_target_data.x), float(wall_target_data.y))
	var wall_side := str(wall_node["wall_side"])
	var climb_start: Dictionary = {}
	var climb_target: Dictionary = {}
	var climb_distance := INF
	for from_node: Dictionary in nodes:
		if from_node.get("kind") != "wall_contact":
			continue
		for to_node: Dictionary in nodes:
			if (
				int(from_node.id) == int(to_node.id)
				or to_node.get("kind") != "wall_contact"
				or from_node.get("wall_side") != to_node.get("wall_side")
			):
				continue
			var from_position: Vector2 = Vector2(from_node.position.x, from_node.position.y)
			var to_position: Vector2 = Vector2(to_node.position.x, to_node.position.y)
			var distance := from_position.distance_to(to_position)
			if (
				absf(from_position.x - to_position.x) <= 3.0
				and distance > 8.0
				and distance < climb_distance
			):
				climb_start = from_node
				climb_target = to_node
				climb_distance = distance
	if not _expect(
		not climb_start.is_empty() and not climb_target.is_empty(),
		"Generated graph did not contain neighboring wall-contact anchors."
	):
		return
	var climb_start_position: Vector2 = Vector2(
		climb_start.position.x, climb_start.position.y
	)
	var climb_target_position: Vector2 = Vector2(
		climb_target.position.x, climb_target.position.y
	)
	var climb_side := str(climb_start.wall_side)
	var climb := await _probe(
		"climb",
		climb_start_position,
		climb_target_position,
		{
			"start_kind": "wall_contact",
			"start_wall_side": climb_side,
			"target_kind": "wall_contact",
			"target_wall_side": climb_side,
		}
	)
	if not _expect(
		climb.get("action_started")
		and climb.get("start_climb_contact")
		and climb.get("landed")
		and climb.get("target_reached"),
		"Climb probe did not physically reach the neighboring wall node: %s." % climb
	):
		return
	var blocked_climb := await _probe(
		"climb",
		climb_start_position,
		climb_target_position,
		{
			"start_kind": "wall_contact",
			"start_wall_side": "left" if climb_side == "right" else "right",
			"target_kind": "wall_contact",
			"target_wall_side": climb_side,
		}
	)
	if not _expect(
		not blocked_climb.get("start_climb_contact")
		and not blocked_climb.get("action_started"),
		"Climb probe accepted a start node with the wrong wall orientation."
	):
		return
	var wall_contact := await _probe(
		"walk",
		wall_target,
		wall_target,
		{
			"start_kind": "wall_contact",
			"start_wall_side": wall_side,
			"target_kind": "wall_contact",
			"target_wall_side": wall_side,
		}
	)
	if not _expect(
		wall_contact.get("action_started")
		and wall_contact.get("landed")
		and wall_contact.get("target_reached"),
		"Wall-contact probe did not confirm the generated anchor and side: %s." % wall_contact
	):
		return
	var wrong_side_contact := await _probe(
		"walk",
		wall_target,
		wall_target,
		{
			"start_kind": "wall_contact",
			"start_wall_side": wall_side,
			"target_kind": "wall_contact",
			"target_wall_side": "right" if wall_side == "left" else "left",
		}
	)
	if not _expect(
		not wrong_side_contact.get("target_reached"),
		"Wall-contact probe accepted the opposite wall orientation."
	):
		return
	var blocked_wall_jump := await _probe(
		"wall_jump",
		wall_target,
		wall_target + Vector2(24.0, -20.0),
		{
			"start_kind": "wall_contact",
			"start_wall_side": "right" if wall_side == "left" else "left",
			"target_kind": "support",
		}
	)
	if not _expect(
		not blocked_wall_jump.get("action_started")
		and not blocked_wall_jump.get("target_reached"),
		"Wall-jump probe accepted contact with the wrong wall side: %s." % blocked_wall_jump
	):
		return
	var wall_blocked := await _probe(
		"walk", Vector2(16.0, 152.0), Vector2(-40.0, 152.0)
	)
	if not _expect(
		not wall_blocked.get("target_reached")
		and wall_blocked.get("reason") == "target_not_reached",
		"Wall-blocked target was accepted as reachable: %s." % wall_blocked
	):
		return
	var unreachable := await _probe(
		"jump", Vector2(160.0, 152.0), Vector2(160.0, -50.0)
	)
	if not _expect(
		not unreachable.get("target_reached")
		and unreachable.get("reason") == "target_not_reached",
		"Physically unreachable jump target was accepted: %s." % unreachable
	):
		return
	var hazard_data := load("res://src/resources/arenas/hazard_arena.tres") as ArenaData
	var high_platform_jump := await _probe(
		"jump", Vector2(108.3333, 232.0), Vector2(108.3333, 152.0), {}, hazard_data
	)
	var high_platform_dash := await _probe(
		"dash",
		Vector2(108.3333, 232.0),
		Vector2(108.3333, 152.0),
		{"direction": Vector2.UP},
		hazard_data
	)
	if not _expect(
		high_platform_jump.get("target_reached", false)
		or high_platform_dash.get("target_reached", false),
		"Neither jump nor dash can reach the hazard arena's raised support."
	):
		return
	print("Directed movement, wall-contact, wall-jump, climb, and blocked probes verified.")
	quit()


func _probe(
	movement: String,
	start: Vector2,
	target: Variant = null,
	extra: Dictionary = {},
	probe_arena: ArenaData = null,
) -> Dictionary:
	var request := {
		"movement": movement,
		"start_position": _vector_to_json(start),
	}
	if target is Vector2:
		request["target_position"] = _vector_to_json(target)
	for key: Variant in extra:
		var value: Variant = extra[key]
		request[key] = _vector_to_json(value) if value is Vector2 else value
	return await MOVEMENT_PROBE.run(self, probe_arena if probe_arena != null else arena_data, request)


func _vector_to_json(value: Vector2) -> Dictionary:
	return {"x": value.x, "y": value.y}
