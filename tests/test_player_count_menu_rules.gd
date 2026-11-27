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
	var menu := main_scene.get_node("PlayerCountMenu") as PlayerCountMenu
	var manager := main_scene.get_node("Arena/MatchManager") as MatchManager
	var player_2 := main_scene.get_node("Arena/Player2") as PlayerController
	var initial_match_state := manager.match_state
	var initial_test_mode := menu.test_cpu_mode
	var initial_bot_enabled := player_2.bot_enabled
	if not _expect(
		menu.menu_buttons.size() == 6
		and menu.menu_buttons[5].text.contains("GAME RULES"),
		"Initial selector does not expose the GAME RULES option."
	):
		return

	menu.selected_index = 5
	menu._confirm_selection()
	await process_frame
	var panel_bounds := menu.rules_panel.get_global_rect()
	var viewport_bounds := menu.get_viewport().get_visible_rect()
	var vertical_scrollbar := menu.rules_scroll.get_v_scroll_bar()
	if not _expect(
		panel_bounds.position.x >= viewport_bounds.position.x
		and panel_bounds.position.y >= viewport_bounds.position.y
		and panel_bounds.end.x <= viewport_bounds.end.x
		and panel_bounds.end.y <= viewport_bounds.end.y,
		"Rules panel is outside the viewport: panel=%s viewport=%s." % [
			panel_bounds, viewport_bounds
		]
	):
		return
	if not _expect(
		vertical_scrollbar.max_value > vertical_scrollbar.page,
		"Rules content is not scrollable: max=%s page=%s." % [
			vertical_scrollbar.max_value, vertical_scrollbar.page
		]
	):
		return
	menu.keyboard_navigator.moved.emit(1)
	if not _expect(
		menu.rules_scroll.scroll_vertical > 0,
		"Keyboard navigation did not scroll the rules content."
	):
		return
	var rules_text := menu.rules_text.text.to_lower()
	if not _expect(
		menu.showing_rules
		and menu.rules_panel.visible
		and not menu.player_panel.visible
		and rules_text.contains("last player to touch")
		and rules_text.contains("1.5 seconds")
		and rules_text.contains("opponent of the opening server"),
		"Rules screen did not show the current scoring and 1.5-second fault rules."
	):
		return
	if not _expect(
		manager.match_state == initial_match_state
		and menu.test_cpu_mode == initial_test_mode
		and player_2.bot_enabled == initial_bot_enabled,
		"Opening game rules changed the match state or selected mode."
	):
		return

	menu.keyboard_navigator.cancelled.emit()
	if not _expect(
		not menu.showing_rules
		and not menu.rules_panel.visible
		and menu.player_panel.visible
		and menu.selected_index == 5,
		"Cancel did not return to the initial selector at the rules option."
	):
		return
	menu._open_rules()
	menu.back_rules_button.pressed.emit()
	if not _expect(
		not menu.showing_rules and menu.player_panel.visible,
		"Rules screen Back button did not return to the initial selector."
	):
		return
	if not _expect(
		manager.match_state == initial_match_state
		and menu.test_cpu_mode == initial_test_mode
		and player_2.bot_enabled == initial_bot_enabled,
		"Leaving game rules changed the match state or selected mode."
	):
		return

	main_scene.queue_free()
	await process_frame
	print("Initial game-rules screen navigation, content, and match-state preservation verified.")
	quit()
