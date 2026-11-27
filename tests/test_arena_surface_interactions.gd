extends SceneTree

const ARENA_TILE_SET := preload("res://assets/sprites/arena/arena_tileset.tres")


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var main_scene := (load("res://src/scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main_scene)
	await process_frame
	paused = false
	var two_players_button: Button = main_scene.get_node(
		"PlayerCountMenu/Panel/MenuScroll/Margins/Content/TwoPlayersButton"
	)
	two_players_button.pressed.emit()
	main_scene.get_node("PlayerCountMenu")._select_level("classic")
	await physics_frame
	var arena: Node = main_scene.get_node("Arena")
	var map: Node2D = arena.get_node("MapRoot/ClassicArenaGeometry")
	_add_trampoline_fixture(map, Vector2(160.0, 120.0))
	var balloon: BalloonController = arena.get_node("Balloon")
	var player: PlayerController = arena.get_node("Player1")
	var player_2: PlayerController = arena.get_node("Player2")
	var match_manager: MatchManager = arena.get_node("MatchManager")
	match_manager.round_intermission = 5.0
	match_manager.setup_generation += 1
	match_manager.match_state = MatchManager.MatchState.ACTIVE
	match_manager.accepting_gameplay_input = true
	match_manager.set_physics_process(false)
	player.global_position = Vector2(32.0, 32.0)
	player_2.global_position = Vector2(288.0, 32.0)
	player.set_physics_process(false)
	player_2.set_physics_process(false)
	var entered_bodies: Array[String] = []
	balloon.body_entered.connect(func(body: Node) -> void: entered_bodies.append("%s:%s" % [body.name, body.get_groups()]))

	balloon.reset_round(Vector2(88, 90))
	balloon.gravity_scale = 0.0
	balloon.linear_velocity = Vector2(0, 100)
	for _frame in range(40):
		await physics_frame
	if not _expect(balloon.global_position.y > 122.0 and not balloon.ground_contact_reported, "Balloon did not pass through the player-only one-way platform: position=%s velocity=%s reported=%s mask=%s frozen=%s waiting=%s." % [balloon.global_position, balloon.linear_velocity, balloon.ground_contact_reported, balloon.collision_mask, balloon.freeze, balloon.waiting_for_first_touch]):
		return

	balloon.reset_round(Vector2(168, 90))
	balloon.gravity_scale = 0.0
	balloon.linear_velocity = Vector2(0, 100)
	for _frame in range(40):
		await physics_frame
	if not _expect(balloon.linear_velocity.y < -100.0 and not balloon.ground_contact_reported, "Trampoline did not bounce the balloon upward without scoring: pos=%s velocity=%s fixture=%s." % [balloon.global_position, balloon.linear_velocity, map.get_node("TrampolineFixture").get_used_cells()]):
		return

	balloon.reset_round(Vector2(48, 88))
	balloon.gravity_scale = 0.0
	var climbable_wall: TileMapLayer = map.get_node("ClimbableWallTiles")
	climbable_wall.add_to_group("scoring_ground")
	balloon.linear_velocity = Vector2(-100, 0)
	for _frame in range(18):
		await physics_frame
	if not _expect(not balloon.ground_contact_reported, "A side collision against a scoring-ground tile incorrectly scored the balloon."):
		return
	if not _expect(
		entered_bodies.any(func(entry: String) -> bool: return entry.begins_with("ClimbableWallTiles:")),
		"Balloon did not reach the wall used to verify side-contact scoring."
	):
		return
	climbable_wall.remove_from_group("scoring_ground")

	balloon.reset_round(Vector2(40, 40))
	balloon.gravity_scale = 0.0
	player.global_position = Vector2(168, 112)
	player.velocity = Vector2(0, 100)
	player.set_physics_process(true)
	for _frame in range(12):
		await physics_frame
	player.set_physics_process(false)
	if not _expect(player.velocity.y < 0.0, "Player did not receive an upward trampoline launch."):
		return

	balloon.reset_round(Vector2(140, 130))
	balloon.gravity_scale = 0.0
	balloon.linear_velocity = Vector2(0, 100)
	match_manager.round_intermission = 5.0
	match_manager.set_physics_process(true)
	var scoring_contacts := [0]
	balloon.ground_touched.connect(func() -> void: scoring_contacts[0] += 1)
	for _frame in range(30):
		await physics_frame
	if not _expect(scoring_contacts[0] == 1, "Scoring floor did not report exactly one balloon contact: count=%s pos=%s reported=%s score=%s bodies=%s." % [scoring_contacts[0], balloon.global_position, balloon.ground_contact_reported, match_manager.player_1_score + match_manager.player_2_score, entered_bodies]):
		return
	balloon._on_body_entered(map.get_node("ScoringFloorTiles"))
	balloon._on_body_entered(map.get_node("ScoringFloorTiles"))
	if not _expect(scoring_contacts[0] == 1, "Repeated scoring-floor contacts produced more than one event in a round."):
		return
	match_manager.round_intermission = 0.05
	await create_timer(0.08).timeout
	if not _expect(match_manager.player_1_score + match_manager.player_2_score == 1, "Scoring floor did not award exactly one point."):
		return
	main_scene.queue_free()
	await process_frame
	print("Balloon platform pass-through, trampoline rebounds, player launch, and scoring-floor response verified.")
	quit()


func _add_trampoline_fixture(map: Node2D, position: Vector2) -> void:
	var fixture := TileMapLayer.new()
	fixture.name = "TrampolineFixture"
	fixture.tile_set = ARENA_TILE_SET
	fixture.position = position
	fixture.add_to_group("trampoline")
	fixture.set_cell(Vector2i.ZERO, 1, Vector2i.ZERO)
	map.add_child(fixture)
