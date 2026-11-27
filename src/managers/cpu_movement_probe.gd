class_name CPUMovementProbe
extends RefCounted

const ARENA_SCENE := preload("res://src/scenes/levels/arena.tscn")
const MAX_PHYSICS_FRAMES := 180
const MovementConstants = preload("res://src/models/player/player_movement_constants.gd")
const SurfaceTechniques = preload("res://src/models/player/player_surface_techniques.gd")


class ProbeBrain:
	extends CPUBrain

	var player: PlayerController
	var movement: String
	var horizontal: float
	var direction: Vector2
	var target: Vector2
	var has_target: bool
	var start_kind: String
	var start_wall_side: String
	var wall_start_checked: bool = false
	var wall_start_valid: bool = false
	var climb_start_checked: bool = false
	var climb_start_valid: bool = false
	var action_started: bool = false


	func _init(
		probe_player: PlayerController,
		probe_movement: String,
		probe_horizontal: float,
		probe_direction: Vector2,
		probe_target: Vector2,
		probe_has_target: bool,
		probe_start_kind: String,
		probe_start_wall_side: String
	) -> void:
		player = probe_player
		movement = probe_movement
		horizontal = probe_horizontal
		direction = probe_direction
		target = probe_target
		has_target = probe_has_target
		start_kind = probe_start_kind
		start_wall_side = probe_start_wall_side


	func decide(_delta: float) -> CPUIntent:
		state = State.CPU_TURNO_PROPIO
		var intent := CPUIntent.new()
		if movement in ["walk", "fall"]:
			intent.horizontal = _horizontal_toward_target()
			action_started = true
		elif movement == "jump":
			intent.horizontal = horizontal
			if not action_started and player.is_on_floor():
				intent.jump = true
				action_started = true
		elif movement == "dash" and not action_started:
			intent.dash = true
			intent.dash_direction = direction.normalized()
			action_started = true
		elif movement == "drop_through":
			intent.down = true
			intent.horizontal = _horizontal_toward_target()
			if (
				not action_started
				and player.is_on_floor()
				and CPUMovementProbe._is_on_one_way_platform(player)
			):
				intent.jump = true
				action_started = true
		elif movement == "wall_jump":
			if wall_start_checked:
				return intent
			wall_start_checked = true
			var wall_direction: float = player._wall_direction_within(
				MovementConstants.WALL_CHECK_DIST
			)
			var expected_direction := CPUMovementProbe._wall_direction_for_side(
				start_wall_side
			)
			if (
				start_kind == "wall_contact"
				and wall_direction != 0.0
				and (expected_direction == 0.0 or wall_direction == expected_direction)
			):
				wall_start_valid = true
				intent.horizontal = wall_direction
				intent.jump = true
				action_started = true
		elif movement == "climb":
			if not climb_start_checked:
				climb_start_checked = true
				var wall_direction: float = player._climbable_wall_direction_within(
					MovementConstants.CLIMB_CHECK_DIST
				)
				var expected_direction := CPUMovementProbe._wall_direction_for_side(
					start_wall_side
				)
				climb_start_valid = (
					start_kind == "wall_contact"
					and wall_direction == expected_direction
				)
			if climb_start_valid:
				intent.grab = true
				intent.up = target.y < player.global_position.y - 1.0
				intent.down = target.y > player.global_position.y + 1.0
				action_started = true
		return intent


	func _horizontal_toward_target() -> float:
		if has_target:
			var offset_x := target.x - player.global_position.x
			return signf(offset_x) if absf(offset_x) > 8.0 else 0.0
		return horizontal


static func run(
	tree: SceneTree,
	arena_data: ArenaData,
	request: Dictionary
) -> Dictionary:
	var movement := str(request.get("movement", ""))
	if movement not in [
		"walk",
		"jump",
		"dash",
		"fall",
		"drop_through",
		"wall_jump",
		"climb",
	]:
		push_error("Unsupported movement probe action '%s'." % movement)
		return {}
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE
	viewport.world_2d = World2D.new()
	viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(viewport)

	var probe_arena := ARENA_SCENE.instantiate()
	probe_arena.process_mode = Node.PROCESS_MODE_ALWAYS
	var scoreboard := probe_arena.get_node_or_null("Scoreboard")
	if scoreboard != null:
		scoreboard.free()
	viewport.add_child(probe_arena)
	await tree.process_frame

	var level_manager := probe_arena.get_node("LevelManager") as LevelManager
	if not level_manager.select_arena(arena_data.id):
		push_error("Movement probe could not select arena '%s'." % arena_data.id)
		viewport.queue_free()
		await tree.process_frame
		return {}

	var match_manager := probe_arena.get_node("MatchManager") as MatchManager
	match_manager.match_state = MatchManager.MatchState.ACTIVE
	match_manager.accepting_gameplay_input = true
	var probe_player := probe_arena.get_node("Player1") as PlayerController
	var other_player := probe_arena.get_node("Player2") as PlayerController
	other_player.set_physics_process(false)
	other_player.collision_layer = 0
	other_player.collision_mask = 0
	var probe_balloon := probe_arena.get_node("Balloon") as BalloonController
	probe_balloon.freeze = true
	probe_balloon.collision_layer = 0
	probe_balloon.collision_mask = 0

	var start_position := _vector_from_json(request["start_position"])
	var horizontal := float(request.get("horizontal", 0.0))
	var direction := (
		_vector_from_json(request["direction"])
		if request.has("direction")
		else Vector2.ZERO
	)
	var has_target := request.has("target_position")
	var target := (
		_vector_from_json(request["target_position"])
		if has_target
		else Vector2.ZERO
	)
	var target_kind := str(request.get("target_kind", "support"))
	var target_wall_side := str(request.get("target_wall_side", ""))
	var start_kind := str(request.get("start_kind", "support"))
	var start_wall_side := str(request.get("start_wall_side", ""))
	probe_player.reset_for_round(start_position)
	probe_player.bot_enabled = true
	var probe_brain := ProbeBrain.new(
		probe_player,
		movement,
		horizontal,
		direction,
		target,
		has_target,
		start_kind,
		start_wall_side
	)
	probe_player.cpu_controller.set_brain(probe_brain)

	var physics_delta := Engine.time_scale / float(Engine.physics_ticks_per_second)
	var minimum_dash_frames := ceili(
		(MovementConstants.DASH_TIME + MovementConstants.DASH_FREEZE) / physics_delta
	)
	var action_start_frame := -1
	var frames := 0
	var left_floor := false
	var landed := false
	var target_reached := false
	for _frame in range(MAX_PHYSICS_FRAMES):
		await tree.physics_frame
		frames += 1
		if probe_brain.action_started and action_start_frame < 0:
			action_start_frame = Engine.get_physics_frames()
		if action_start_frame < 0:
			if (
				movement == "wall_jump"
				and probe_brain.wall_start_checked
			) or (
				movement == "climb"
				and probe_brain.climb_start_checked
				and not probe_brain.climb_start_valid
			):
				break
			continue
		if target_kind == "wall_contact" and has_target:
			if (
				probe_player.global_position.distance_to(target) <= 8.0
				and _has_wall_contact(probe_player, target_wall_side)
			):
				target_reached = true
				landed = true
		elif not probe_player.is_on_floor():
			left_floor = true
		elif has_target and probe_player.global_position.distance_to(target) <= 8.0:
			target_reached = true
			landed = true
		elif movement != "walk" and left_floor and (
			movement != "dash"
			or (
				Engine.get_physics_frames() - action_start_frame >= minimum_dash_frames
				and probe_player.movement_state != PlayerController.MovementState.DASH
			)
		):
			landed = true
		if (
			has_target
			and movement in ["walk", "fall"]
			and probe_player.is_on_floor()
			and probe_player.is_on_wall()
			and absf(target.x - probe_player.global_position.x) > 8.0
		):
			break
		if landed:
			break

	var final_position := probe_player.global_position
	var final_wall_direction := probe_player._wall_direction_within(
		MovementConstants.WALL_CHECK_DIST
	)
	viewport.queue_free()
	await tree.process_frame
	return {
		"level": arena_data.id,
		"movement": movement,
		"start_position": _vector_to_json(start_position),
		"target_position": _vector_to_json(target) if has_target else null,
		"target_kind": target_kind,
		"target_wall_side": target_wall_side,
		"start_kind": start_kind,
		"start_wall_side": start_wall_side,
		"start_wall_contact": probe_brain.wall_start_valid,
		"start_climb_contact": probe_brain.climb_start_valid,
		"final_wall_direction": final_wall_direction,
		"action_started": probe_brain.action_started,
		"landed": landed,
		"target_reached": target_reached,
		"landing_position": _vector_to_json(final_position) if landed else null,
		"final_position": _vector_to_json(final_position),
		"physics_frames_elapsed": frames,
		"physics_delta": physics_delta,
		"reason": (
			"target_not_reached"
			if has_target and not target_reached
			else ""
			if landed
			else "target_not_reached"
			if has_target
			else "jump_start_not_grounded"
			if movement == "jump" and not probe_brain.action_started
			else "landing_timeout"
		),
	}


static func _is_on_one_way_platform(player: PlayerController) -> bool:
	return SurfaceTechniques.is_on_one_way_platform(player)


static func _has_wall_contact(player: PlayerController, wall_side: String) -> bool:
	var wall_direction := player._wall_direction_within(MovementConstants.WALL_CHECK_DIST)
	var expected_direction := _wall_direction_for_side(wall_side)
	return wall_direction != 0.0 and (
		expected_direction == 0.0 or wall_direction == expected_direction
	)


static func _wall_direction_for_side(wall_side: String) -> float:
	match wall_side:
		"left":
			return -1.0
		"right":
			return 1.0
	return 0.0


static func _vector_from_json(value: Dictionary) -> Vector2:
	return Vector2(float(value["x"]), float(value["y"]))


static func _vector_to_json(value: Vector2) -> Dictionary:
	return {"x": value.x, "y": value.y}
