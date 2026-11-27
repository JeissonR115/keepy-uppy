extends SceneTree

const INTERCEPTION_PREDICTOR := preload("res://src/models/player/cpu_interception_predictor.gd")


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
	var menu: PlayerCountMenu = main_scene.get_node("PlayerCountMenu")
	menu._select_player_count(2)
	menu._select_level("classic")
	await process_frame
	var arena: Node = main_scene.get_node("Arena")
	var balloon := arena.get_node("Balloon") as BalloonController
	var level_manager := arena.get_node("LevelManager") as LevelManager
	var bounds := level_manager.active_arena.playable_bounds
	balloon.air_resistance = 0.0
	balloon.horizontal_damping = 0.0
	balloon.gravity_scale = 0.0
	balloon.waiting_for_first_touch = false

	var wall := StaticBody2D.new()
	wall.position = Vector2(220.0, 100.0)
	wall.collision_layer = 1
	var wall_shape := CollisionShape2D.new()
	var wall_rectangle := RectangleShape2D.new()
	wall_rectangle.size = Vector2(4.0, 100.0)
	wall_shape.shape = wall_rectangle
	wall.add_child(wall_shape)
	arena.add_child(wall)
	await physics_frame
	var wall_start := Vector2(185.0, 100.0)
	balloon.global_position = wall_start
	balloon.linear_velocity = Vector2(180.0, 0.0)
	balloon.sleeping = false
	balloon.gravity_scale = balloon.gravity_strength
	var wall_interception := INTERCEPTION_PREDICTOR.predict(
		balloon, wall_start, bounds, 110.0, 0.5
	)
	if not _expect(
		wall_interception["found"] and wall_interception["position"].x < 209.0,
		"Interception prediction did not account for the internal wall rebound."
	):
		return
	balloon.gravity_scale = 0.0
	var wall_trace := INTERCEPTION_PREDICTOR.trace(balloon, bounds, 0.25)
	if not _expect(
		_rebounds_before_wall(wall_trace, 220.0),
		"Predicted balloon trace passed through the arena wall."
	):
		return
	balloon.global_position = wall_start
	balloon.linear_velocity = Vector2(180.0, 0.0)
	balloon.sleeping = false
	await _advance_balloon(balloon, 15)
	if not _expect(
		balloon.linear_velocity.x < 0.0
		and absf(wall_trace[-1].x - balloon.global_position.x) <= 5.0,
		"Wall rebound prediction did not match the live collision outcome."
	):
		return

	wall.position = Vector2(-200.0, -200.0)
	var platform := StaticBody2D.new()
	platform.position = Vector2(160.0, 110.0)
	platform.collision_layer = 1
	var platform_shape := CollisionShape2D.new()
	var platform_rectangle := RectangleShape2D.new()
	platform_rectangle.size = Vector2(80.0, 4.0)
	platform_shape.shape = platform_rectangle
	platform.add_child(platform_shape)
	arena.add_child(platform)
	await physics_frame
	var platform_start := Vector2(160.0, 65.0)
	balloon.global_position = platform_start
	balloon.linear_velocity = Vector2(0.0, 160.0)
	balloon.sleeping = false
	var platform_trace := INTERCEPTION_PREDICTOR.trace(balloon, bounds, 0.5)
	if not _expect(
		_rebounds_before_platform(platform_trace, 108.0),
		"Predicted balloon trace passed through the platform."
	):
		return
	balloon.global_position = platform_start
	balloon.linear_velocity = Vector2(0.0, 160.0)
	balloon.sleeping = false
	await _advance_balloon(balloon, 30)
	if not _expect(
		balloon.linear_velocity.y < 0.0
		and absf(platform_trace[-1].y - balloon.global_position.y) <= 6.0,
		"Platform rebound prediction did not match the live collision outcome."
	):
		return

	main_scene.queue_free()
	await process_frame
	print("CPU balloon trace matches live wall and platform rebounds.")
	quit()


func _advance_balloon(balloon: BalloonController, frames: int) -> void:
	for _frame in range(frames):
		await physics_frame


func _rebounds_before_wall(trace: PackedVector2Array, wall_center_x: float) -> bool:
	if trace.size() < 3:
		return false
	var furthest_x := trace[0].x
	for point: Vector2 in trace:
		furthest_x = maxf(furthest_x, point.x)
	return furthest_x <= wall_center_x - 11.0 and trace[-1].x < furthest_x


func _rebounds_before_platform(trace: PackedVector2Array, platform_top: float) -> bool:
	if trace.size() < 3:
		return false
	var lowest_y := trace[0].y
	for point: Vector2 in trace:
		lowest_y = maxf(lowest_y, point.y)
	return lowest_y <= platform_top - 9.0 and trace[-1].y < lowest_y
