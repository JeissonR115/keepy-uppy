extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _prepare_contact(
	balloon: BalloonController,
	manager: MatchManager,
	player: PlayerController,
	player_position: Vector2,
	player_velocity: Vector2,
	balloon_position: Vector2
) -> void:
	player.global_position = Vector2(280, 40)
	player.velocity = Vector2.ZERO
	balloon.reset_round(balloon_position)
	await physics_frame
	balloon.arm_for_serve()
	balloon.player_contact_area.monitoring = false
	player.global_position = player_position
	player.velocity = player_velocity
	manager.set_next_server(player)


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	var two_players_button: Button = main_scene.get_node(
		"PlayerCountMenu/Panel/MenuScroll/Margins/Content/TwoPlayersButton"
	)
	two_players_button.pressed.emit()
	main_scene.get_node("PlayerCountMenu")._select_level("classic")

	var arena: Node = main_scene.get_node("Arena")
	var balloon: BalloonController = arena.get_node("Balloon")
	var player: PlayerController = arena.get_node("Player1")
	var manager: MatchManager = arena.get_node("MatchManager")
	for _frame in range(6):
		if manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if not _expect(
		manager.match_state == MatchManager.MatchState.ACTIVE,
		"Match setup did not finish before preparing balloon contacts."
	):
		return
	manager.round_intermission = 2.0
	player.collision_layer = 0
	await _prepare_contact(
		balloon, manager, player, Vector2(100, 106), Vector2.ZERO, Vector2(100, 90)
	)
	balloon._on_player_contact_area_body_entered(player)
	if not _expect(
		balloon.pending_contact_impulses.has(player.get_instance_id()),
		"An armed in-turn contact did not create a pending impulse."
	):
		return
	player.global_position = Vector2(280, 40)
	manager.resolve_pending_contacts()
	await physics_frame
	var base_velocity: Vector2 = balloon.linear_velocity
	if not _expect(
		base_velocity.y < 0.0 and absf(base_velocity.x) < 10.0,
		"A stationary upward contact did not launch straight up: velocity=%s state=%s." % [
			base_velocity, manager.match_state
		]
	):
		return

	await _prepare_contact(
		balloon, manager, player, Vector2(100, 106), Vector2(140, 0), Vector2(100, 90)
	)
	balloon._on_player_contact_area_body_entered(player)
	player.global_position = Vector2(280, 40)
	manager.resolve_pending_contacts()
	await physics_frame
	var moving_velocity: Vector2 = balloon.linear_velocity
	if not _expect(
		moving_velocity.x > 0.0 and moving_velocity.y < 0.0
		and moving_velocity.length() > base_velocity.length(),
		"Player movement did not affect balloon launch direction and speed: base=%s moving=%s." % [
			base_velocity, moving_velocity
		]
	):
		return

	await _prepare_contact(
		balloon, manager, player, Vector2(180, 106), Vector2.ZERO, Vector2(100, 90)
	)
	balloon.apply_dash_rescue(player, Vector2.RIGHT)
	player.global_position = Vector2(280, 40)
	manager.resolve_pending_contacts()
	await physics_frame
	var base_dash_speed := balloon.linear_velocity.length()
	await _prepare_contact(
		balloon, manager, player, Vector2(180, 106), Vector2(200, 0), Vector2(100, 90)
	)
	balloon.apply_dash_rescue(player, Vector2.RIGHT)
	player.global_position = Vector2(280, 40)
	manager.resolve_pending_contacts()
	await physics_frame
	if not _expect(
		balloon.linear_velocity.length() > base_dash_speed
		and balloon.linear_velocity.length() <= balloon.max_dash_rescue_impulse / balloon.mass + 0.1,
		"Dash rescue did not scale with movement within its configured impulse cap: base=%s moving=%s max=%s." % [
			base_dash_speed,
			balloon.linear_velocity.length(),
			balloon.max_dash_rescue_impulse / balloon.mass,
		]
	):
		return

	await _prepare_contact(
		balloon, manager, player, Vector2(100, 74), Vector2.ZERO, Vector2(100, 90)
	)
	balloon._on_player_contact_area_body_entered(player)
	player.global_position = Vector2(280, 40)
	manager.resolve_pending_contacts()
	balloon.scoring_ground_contact_from_above = true
	balloon._on_body_entered(
		arena.get_node("MapRoot/ClassicArenaGeometry/ScoringFloorTiles")
	)
	await process_frame
	if not _expect(
		manager.round_faulting_player == player
		and manager.match_state == manager.MatchState.ROUND_OVER
		and manager.round_end_reason == "downward_hit"
		and manager.player_2_score == 0,
		"A first downward-directed contact did not replay the point without awarding a point."
	):
		return

	print("Normal and dash launch direction, speed scaling, caps, and downward-hit fault verified.")
	quit()
