extends SceneTree

const LOCAL_BRAIN := preload("res://src/models/player/local_brain.gd")
const TEST_CPU_BRAIN := preload("res://src/models/player/test_cpu_brain.gd")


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
	var player: PlayerController = main_scene.get_node("Arena/Player2")
	var scoreboard: Node = main_scene.get_node("Arena/Scoreboard")
	if not _expect(
		main_scene.find_child("PythonPolicyMatchCoordinator", true, false) == null
		and scoreboard.get_node_or_null("HUD/ScoreRow/PythonStatusButton") == null,
		"Playable scenes created a Python coordinator or status indicator."
	):
		return

	menu._select_player_count(1)
	menu._select_level("classic")
	await process_frame
	if not _expect(
		player.bot_enabled
		and player.cpu_controller.active_brain.get_script() == LOCAL_BRAIN
		and main_scene.find_child("PythonPolicyMatchCoordinator", true, false) == null,
		"Normal one-player mode did not use only the local GDScript brain."
	):
		return

	menu.open_menu()
	menu._select_test_cpu_mode()
	menu._select_level("classic")
	await process_frame
	if not _expect(
		player.bot_enabled
		and player.cpu_controller.active_brain.get_script() == TEST_CPU_BRAIN
		and main_scene.find_child("PythonPolicyMatchCoordinator", true, false) == null,
		"Test CPU mode started Python or selected the wrong brain."
	):
		return

	menu.open_menu()
	menu._select_player_count(2)
	menu._select_level("classic")
	await process_frame
	if not _expect(
		not player.bot_enabled
		and player.cpu_controller.active_brain.get_script() == LOCAL_BRAIN
		and main_scene.find_child("PythonPolicyMatchCoordinator", true, false) == null,
		"Two-player mode started Python or changed the local-player brain."
	):
		return

	main_scene.free()
	print("Playable one-player, Test CPU, and two-player flows do not start Python.")
	quit()
