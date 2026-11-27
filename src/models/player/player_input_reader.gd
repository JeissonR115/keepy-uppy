class_name PlayerInputReader
extends Node

var input_prefix: String = PlayerActionCatalog.PLAYER_ONE_PREFIX
var keyboard_source := PlayerKeyboardInputSource.new()
var source: PlayerInputSource = keyboard_source


func configure(prefix: String) -> void:
	input_prefix = prefix
	keyboard_source.configure(input_prefix)
	source = keyboard_source


func set_source(input_source: PlayerInputSource) -> bool:
	if input_source == null:
		push_error("Player input source cannot be null.")
		return false
	if not input_source.configure(input_prefix):
		push_error("Input source does not support player %s." % input_prefix)
		return false
	if source != input_source:
		source.reset()
	input_source.reset()
	source = input_source
	return true


func use_keyboard_source() -> void:
	keyboard_source.configure(input_prefix)
	keyboard_source.reset()
	source = keyboard_source


func reset_source() -> void:
	source.reset()


func get_axis(negative_action: String, positive_action: String) -> float:
	return source.get_axis(negative_action, positive_action)


func vertical_intent() -> float:
	return get_axis(PlayerActionCatalog.ACTION_UP, PlayerActionCatalog.ACTION_DOWN)


func is_just_pressed(action_suffix: String) -> bool:
	return source.is_just_pressed(action_suffix)


func is_pressed(action_suffix: String) -> bool:
	return source.is_pressed(action_suffix)


func is_just_released(action_suffix: String) -> bool:
	return source.is_just_released(action_suffix)


func horizontal_intent() -> float:
	return get_axis(PlayerActionCatalog.ACTION_LEFT, PlayerActionCatalog.ACTION_RIGHT)


func dash_direction(horizontal_input: float) -> Vector2:
	return Vector2(
		horizontal_input,
		get_axis(PlayerActionCatalog.ACTION_UP, PlayerActionCatalog.ACTION_DOWN)
	)


func jump_held() -> bool:
	return is_pressed(PlayerActionCatalog.ACTION_JUMP)
