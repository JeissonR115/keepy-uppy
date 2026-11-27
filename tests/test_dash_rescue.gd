extends SceneTree

var rescue_count: int = 0
var rescued_direction: Vector2


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _on_dash_rescued(_player: CharacterBody2D, direction: Vector2) -> void:
	rescue_count += 1
	rescued_direction = direction


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	var two_players_button: Button = main_scene.get_node(
		"PlayerCountMenu/Panel/MenuScroll/Margins/Content/TwoPlayersButton"
	)
	two_players_button.pressed.emit()
	main_scene.get_node("PlayerCountMenu")._select_level("classic")

	var player: CharacterBody2D = main_scene.get_node("Arena/Player1")
	var balloon: RigidBody2D = main_scene.get_node("Arena/Balloon")
	balloon.max_hit_speed = balloon.max_dash_rescue_impulse
	balloon.max_horizontal_speed = balloon.max_dash_rescue_impulse
	var match_manager: Node = main_scene.get_node("Arena/MatchManager")
	for _frame in range(6):
		if match_manager.match_state == MatchManager.MatchState.ACTIVE:
			break
		await physics_frame
	if not _expect(
		match_manager.match_state == MatchManager.MatchState.ACTIVE,
		"Match setup did not finish before preparing dash rescue."
	):
		return
	var rescue_area: Area2D = player.get_node("DashRescueArea")
	balloon.dash_rescued.connect(_on_dash_rescued)
	player.global_position = Vector2(120, 90)
	player.velocity = Vector2.ZERO
	balloon.reset_round(Vector2(160, 90))
	match_manager.set_next_server(player)
	await physics_frame
	balloon.arm_for_serve()

	if not _expect(
		not rescue_area.monitoring and player.get_node_or_null("PlayerHair") != null,
		"Dash zone should start inactive while cosmetic hair remains visible."
	):
		return
	Input.action_press("player_1_right")
	Input.action_press("player_1_dash")
	for _frame in range(8):
		await physics_frame
		if rescue_area.monitoring:
			break
	if not _expect(
		rescue_area.monitoring and player.get_node_or_null("PlayerHair") != null,
		"Dash zone did not activate while the player's cosmetic hair remained present."
	):
		return
	for _frame in range(3):
		await physics_frame
	if not _expect(
		rescue_count == 1,
		"The active dash zone did not rescue the balloon exactly once: count=%s player=%s balloon=%s direction=%s." % [
			rescue_count, player.global_position, balloon.global_position, player.dash_direction
		]
	):
		return
	if not _expect(
		rescued_direction.x > 0.9 and absf(rescued_direction.y) < 0.3,
		"Rescue launch did not follow the horizontal dash direction."
	):
		return
	for _frame in range(2):
		await physics_frame
	if not _expect(balloon.linear_velocity.x > 0.0, "Dash rescue did not apply an impulse to the balloon."):
		return
	if not _expect(
		balloon.linear_velocity.length() > balloon.max_player_hit_impulse / balloon.mass,
		"Dash rescue did not create a stronger, distinct impulse than a normal hit."
	):
		return

	balloon.reset_round(Vector2(280, 80))
	for _frame in range(2):
		await physics_frame
	balloon.reset_round(player.global_position + player.dash_direction * 8.0)
	for _frame in range(3):
		await physics_frame
	if not _expect(rescue_count <= 2, "One dash activation exceeded its primary rescue plus one afterimage rescue."):
		return

	for _frame in range(20):
		await physics_frame
	if not _expect(
		not rescue_area.monitoring and player.get_node_or_null("PlayerHair") != null,
		"Dash zone outlived its active interval or the player's hair disappeared."
	):
		return

	Input.action_release("player_1_right")
	Input.action_release("player_1_dash")
	print("Dash rescue direction, one afterimage bonus rescue, and effect lifetime verified.")
	quit()
