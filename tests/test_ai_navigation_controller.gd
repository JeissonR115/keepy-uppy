extends SceneTree

const NavigationMap = preload("res://src/models/ai/ai_navigation_map.gd")
const NavigationSurface = preload("res://src/models/ai/ai_navigation_surface.gd")
const Planner = preload("res://src/models/ai/ai_navigation_planner.gd")


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _command(
	horizontal: float = 0.0,
	vertical: float = 0.0,
	held: PackedStringArray = PackedStringArray(),
	pressed: PackedStringArray = PackedStringArray()
) -> PlayerInputCommand:
	var result := PlayerInputCommand.new()
	result.horizontal = horizontal
	result.vertical = vertical
	result.held_actions = held
	result.just_pressed_actions = pressed
	return result


func _run() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_ai_match()
	menu._select_level("classic")
	var arena: Node = main_scene.get_node("Arena")
	var manager: MatchManager = arena.get_node("MatchManager")
	var player: PlayerController = arena.get_node("Player2")
	(arena.get_node("AIController") as AIController).deactivate()
	for _frame in range(12):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if not _expect(manager.match_state == MatchManager.MatchState.ACTIVE, "Match did not become active."):
		return
	var source := PlayerCommandInputSource.new()
	if not _expect(player.set_ai_input_source(source), "Could not install command input on P2."):
		return

	player.reset_for_round(Vector2(160.0, 152.0))
	for _frame in range(4):
		await physics_frame
	var start_x := player.global_position.x
	source.submit(_command(1.0))
	for _frame in range(10):
		await physics_frame
	if not _expect(player.global_position.x > start_x + 8.0, "Walk command did not move the controller."):
		return

	player.reset_for_round(Vector2(160.0, 152.0))
	source.submit(_command())
	for _frame in range(4):
		await physics_frame
	source.submit(Planner.command_for_transition({"action": "jump"}, player.global_position, Vector2(190.0, 90.0)))
	var jump_start := player.global_position.y
	for _frame in range(10):
		await physics_frame
	if not _expect(player.global_position.y < jump_start - 20.0, "Jump edge/hold did not produce a controller jump."):
		return
	source.submit(_command())
	for _frame in range(55):
		await physics_frame

	var navigation = NavigationMap.build(manager.get_parent().get_node("LevelManager").get_selected_arena())
	var walk_surface = navigation.find_surface_at(player.global_position)
	if not _expect(walk_surface != null, "Current PlayerController location was not represented as a support region."):
		return
	var walk_start := Vector2((walk_surface.left + walk_surface.right) * 0.5, walk_surface.top - 8.0)
	player.reset_for_round(walk_start)
	source.submit(_command())
	for _frame in range(4):
		await physics_frame
	source.submit(Planner.command_for_transition({"action": "walk"}, player.global_position, Vector2(walk_start.x + 40.0, walk_surface.top)))
	for _frame in range(12):
		await physics_frame
	if not _expect(player.global_position.x > walk_start.x + 20.0, "Controller could not traverse a route-generated walk command."):
		return
	var jump_transition: Dictionary = {}
	var jump_source
	var jump_target
	for candidate in navigation.transitions:
		if candidate.action != "jump" or candidate.from != walk_surface.id:
			continue
		var source_surface = navigation.get_surface_by_id(candidate.from)
		var destination_surface = navigation.get_surface_by_id(candidate.to)
		jump_transition = candidate
		jump_source = source_surface
		jump_target = destination_surface
		break
	if not _expect(not jump_transition.is_empty(), "No conservative controller jump edge was generated."):
		return
	var jump_x := (maxf(jump_source.left, jump_target.left) + minf(jump_source.right, jump_target.right)) * 0.5
	player.reset_for_round(Vector2(jump_x, jump_source.top - 8.0))
	source.submit(_command())
	for _frame in range(4):
		await physics_frame
	source.submit(Planner.command_for_transition(jump_transition, player.global_position, Vector2(jump_x, jump_target.top)))
	for _frame in range(50):
		await physics_frame
		if player.is_on_floor() and absf(player.global_position.y - (jump_target.top - 8.0)) <= 4.0:
			break
	if not _expect(
		player.is_on_floor() and absf(player.global_position.y - (jump_target.top - 8.0)) <= 4.0,
		"Generated jump edge did not land on its target using PlayerController."
	):
		return

	var platform: AINavigationSurface
	for surface in navigation.surfaces:
		if surface.role == NavigationSurface.Role.ONE_WAY:
			platform = surface
			break
	if not _expect(platform != null, "Classic arena has no one-way platform candidate."):
		return
	player.reset_for_round(Vector2((platform.left + platform.right) * 0.5, platform.top - 8.0))
	source.submit(_command())
	for _frame in range(4):
		await physics_frame
	var drop_start := player.global_position.y
	source.submit(Planner.command_for_transition({"action": "drop"}, player.global_position, Vector2(player.global_position.x, platform.top + 24.0)))
	for _frame in range(12):
		await physics_frame
	if not _expect(player.global_position.y > drop_start + 8.0, "Jump-plus-down did not drop through the one-way platform."):
		return

	var wall: Rect2 = navigation.climbable_walls[0]
	player.reset_for_round(Vector2(wall.position.x - 5.0, wall.position.y + maxf(wall.size.y * 0.5, 16.0)))
	source.submit(_command())
	for _frame in range(3):
		await physics_frame
	var climb_start_y := player.global_position.y
	source.submit(Planner.command_for_transition({"action": "climb"}, player.global_position, Vector2(player.global_position.x, wall.position.y - 24.0)))
	for _frame in range(8):
		await physics_frame
	if not _expect(player.movement_state == PlayerController.MovementState.CLIMB, "Grab did not attach to extracted climbable geometry."):
		return
	if not _expect(player.global_position.y < climb_start_y - 2.0, "Climb input did not move upward along the wall."):
		return
	source.submit(Planner.command_for_transition({"action": "wall_jump"}, player.global_position, Vector2(player.global_position.x - 32.0, player.global_position.y - 40.0)))
	for _frame in range(3):
		await physics_frame
	if not _expect(player.velocity.y < 0.0 and player.movement_state == PlayerController.MovementState.NORMAL, "Wall jump did not use the shared controller."):
		return

	player.reset_for_round(Vector2(160.0, 152.0))
	source.submit(_command())
	for _frame in range(4):
		await physics_frame
	source.submit(Planner.command_for_transition({"action": "dash"}, player.global_position, Vector2(240.0, 152.0)))
	for _frame in range(3):
		await physics_frame
	if not _expect(player.movement_state == PlayerController.MovementState.DASH, "Dash edge did not enter the controller dash state."):
		return

	for transition in navigation.transitions:
		if not _expect(transition.validated and transition.action in ["walk", "jump", "climb", "drop"], "Topology exposed an unsupported transition."):
			return
	print("Walk, jump, wall jump, climb, one-way descent, and dash executed through PlayerController; unvalidated transition types were excluded.")
	main_scene.queue_free()
	await process_frame
	quit(0)
