extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame

	var arena: Node = main_scene.get_node("Arena")
	var player_1: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	var balloon: BalloonController = arena.get_node("Balloon")
	var match_manager: MatchManager = arena.get_node("MatchManager")
	var level_manager: LevelManager = arena.get_node("LevelManager")
	var arena_data := level_manager.get_selected_arena()
	if not _expect(arena_data != null, "Observation test requires the active arena resource."):
		return

	match_manager.set_next_server(player_2)
	var observation := AIObservation.capture(
		player_1, player_2, balloon, match_manager, arena_data
	)
	if not _expect(observation != null, "Could not capture a valid AI observation."):
		return
	if not _expect(
		observation.schema_version == AIObservation.SCHEMA_VERSION
		and observation.physics_tick == Engine.get_physics_frames()
		and observation.controlled_player_id == PlayerActionCatalog.PLAYER_TWO_PREFIX,
		"Observation schema metadata or controlled-player identity is incorrect."
	):
		return
	var player_1_observation := AIObservation.capture(
		player_1,
		player_2,
		balloon,
		match_manager,
		arena_data,
		PlayerActionCatalog.PLAYER_ONE_PREFIX
	)
	if not _expect(
		player_1_observation != null
		and player_1_observation.controlled_player_id == PlayerActionCatalog.PLAYER_ONE_PREFIX,
		"Observation could not identify P1 as the controlled episode side."
	):
		return
	if not _expect(
		observation.match_state == "setting_up"
		and observation.match_mode == "local_two_player"
		and observation.expected_balloon_player_id == PlayerActionCatalog.PLAYER_TWO_PREFIX
		and observation.round_server_id == PlayerActionCatalog.PLAYER_TWO_PREFIX
		and observation.next_server_id == PlayerActionCatalog.PLAYER_TWO_PREFIX
		and observation.last_valid_toucher_id == PlayerActionCatalog.PLAYER_TWO_PREFIX
		and observation.priority_player_id == PlayerActionCatalog.PLAYER_TWO_PREFIX,
		"Match state or stable turn/player IDs were not mapped correctly."
	):
		return
	if not _expect(
		observation.player_1_position == player_1.global_position
		and observation.player_2_position == player_2.global_position
		and observation.balloon_position == balloon.global_position
		and observation.balloon_velocity == balloon.linear_velocity
		and is_equal_approx(
			observation.balloon_collision_radius,
			balloon.balloon_collision_radius
		)
		and observation.balloon_collision_mask == balloon.collision_mask
		and is_equal_approx(
			observation.balloon_trampoline_rebound_speed,
			balloon.trampoline_rebound_speed
		)
		and observation.arena_id == arena_data.id
		and observation.arena_playable_bounds == arena_data.playable_bounds
		and typeof(observation.player_2_position) == TYPE_VECTOR2
		and typeof(observation.match_state) == TYPE_STRING
		and typeof(observation.arena_playable_bounds) == TYPE_RECT2,
		"Observation values or primitive field types do not match their authoritative sources."
	):
		return
	for property_info: Dictionary in observation.get_property_list():
		if (property_info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0:
			continue
		var property_value: Variant = observation.get(property_info.name)
		if not _expect(
			typeof(property_value) != TYPE_OBJECT
			and typeof(property_value) != TYPE_ARRAY
			and typeof(property_value) != TYPE_DICTIONARY,
			"Observation exposed a live engine object or mutable collection: %s." % property_info.name
		):
			return

	var saved_player_position := observation.player_2_position
	var saved_gravity_strength := observation.balloon_gravity_strength
	player_2.global_position += Vector2(3.0, 0.0)
	balloon.gravity_strength += 0.25
	if not _expect(
		observation.player_2_position == saved_player_position
		and is_equal_approx(observation.balloon_gravity_strength, saved_gravity_strength),
		"Captured observation changed when live engine state changed."
	):
		return

	main_scene.queue_free()
	await process_frame
	print("Versioned observation values, stable IDs, and snapshot isolation verified.")
	quit()
