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
		and menu.menu_buttons[5].text.contains("HOW TO PLAY"),
		"Initial selector does not expose the HOW TO PLAY option."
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
		and rules_text.contains("last player to rescue")
		and rules_text.contains("1.5 seconds")
		and rules_text.contains("opponent of the opening server")
		and rules_text.contains("player 1 controls")
		and rules_text.contains("player 2 controls")
		and rules_text.contains("one-way platforms"),
		"How-to-play screen did not show the current rules and movement instructions."
	):
		return
	if not _expect(
		manager.match_state == initial_match_state
		and menu.test_cpu_mode == initial_test_mode
		and player_2.bot_enabled == initial_bot_enabled,
		"Opening How to Play changed the match state or selected mode."
	):
		return

	var left_action := PlayerActionCatalog.action_name(
		PlayerActionCatalog.PLAYER_ONE_PREFIX, PlayerActionCatalog.ACTION_LEFT
	)
	var down_action := PlayerActionCatalog.action_name(
		PlayerActionCatalog.PLAYER_TWO_PREFIX, PlayerActionCatalog.ACTION_DOWN
	)
	var saved_left_events := InputMap.action_get_events(left_action)
	var saved_down_events := InputMap.action_get_events(down_action)
	var remapped_event := InputEventKey.new()
	remapped_event.physical_keycode = KEY_Z
	InputMap.action_erase_events(left_action)
	InputMap.action_add_event(left_action, remapped_event)
	InputMap.action_erase_events(down_action)
	menu.keyboard_navigator.cancelled.emit()
	menu._open_rules()
	var remapped_text := menu.rules_text.text
	if not _expect(
		remapped_text.contains("LEFT %s" % remapped_event.as_text())
		and remapped_text.contains("DOWN UNBOUND"),
		"How-to-play controls did not reflect remapped or unassigned keys."
	):
		return
	InputMap.action_erase_events(left_action)
	InputMap.action_erase_events(down_action)
	for event: InputEvent in saved_left_events:
		InputMap.action_add_event(left_action, event)
	for event: InputEvent in saved_down_events:
		InputMap.action_add_event(down_action, event)
	menu.keyboard_navigator.cancelled.emit()
	menu._open_rules()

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
		"How-to-play Back button did not return to the initial selector."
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
	print("Initial How-to-Play navigation, current bindings, and match-state preservation verified.")
	quit()
