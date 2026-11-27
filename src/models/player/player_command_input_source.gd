class_name PlayerCommandInputSource
extends PlayerInputSource

var _command := PlayerInputCommand.new()


func configure(player_prefix: String) -> bool:
	return [
		PlayerActionCatalog.PLAYER_ONE_PREFIX,
		PlayerActionCatalog.PLAYER_TWO_PREFIX,
	].has(player_prefix)


func submit(command: PlayerInputCommand) -> void:
	if command == null:
		push_error("Player command input source cannot accept a null command.")
		return
	_command = PlayerInputCommand.new()
	_command.horizontal = clampf(command.horizontal, -1.0, 1.0)
	_command.vertical = clampf(command.vertical, -1.0, 1.0)
	_command.held_actions = command.held_actions.duplicate()
	_command.just_pressed_actions = command.just_pressed_actions.duplicate()
	_command.just_released_actions = command.just_released_actions.duplicate()


func get_axis(negative_action: String, positive_action: String) -> float:
	if (
		negative_action == PlayerActionCatalog.ACTION_LEFT
		and positive_action == PlayerActionCatalog.ACTION_RIGHT
	):
		return _command.horizontal
	if (
		negative_action == PlayerActionCatalog.ACTION_UP
		and positive_action == PlayerActionCatalog.ACTION_DOWN
	):
		return _command.vertical
	push_error("Unsupported player command axis: %s / %s." % [negative_action, positive_action])
	return 0.0


func is_just_pressed(action_suffix: String) -> bool:
	return _consume_edge(_command.just_pressed_actions, action_suffix)


func is_pressed(action_suffix: String) -> bool:
	if _command.held_actions.has(action_suffix):
		return true
	if action_suffix == PlayerActionCatalog.ACTION_LEFT:
		return _command.horizontal < 0.0
	if action_suffix == PlayerActionCatalog.ACTION_RIGHT:
		return _command.horizontal > 0.0
	if action_suffix == PlayerActionCatalog.ACTION_UP:
		return _command.vertical < 0.0
	if action_suffix == PlayerActionCatalog.ACTION_DOWN:
		return _command.vertical > 0.0
	return false


func is_just_released(action_suffix: String) -> bool:
	return _consume_edge(_command.just_released_actions, action_suffix)


func reset() -> void:
	_command = PlayerInputCommand.new()


func _consume_edge(edges: PackedStringArray, action_suffix: String) -> bool:
	var edge_index := edges.find(action_suffix)
	if edge_index < 0:
		return false
	edges.remove_at(edge_index)
	return true
