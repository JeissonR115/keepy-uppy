class_name AIAction
extends RefCounted

enum Intent { WAIT, RECOVER, INTERCEPT, RETURN, JUMP_INTERCEPT, DASH_INTERCEPT }

var intent: Intent:
	get:
		return _intent
var intent_id: String:
	get:
		return _intent_id
var score: float:
	get:
		return _score
var reason: String:
	get:
		return _reason
var eligible: bool:
	get:
		return _eligible
var horizontal: float:
	get:
		return _horizontal
var vertical: float:
	get:
		return _vertical
var jump_held: bool:
	get:
		return _jump_held
var jump_pressed: bool:
	get:
		return _jump_pressed
var dash_pressed: bool:
	get:
		return _dash_pressed

var _intent: Intent
var _intent_id: String
var _score: float
var _reason: String
var _eligible: bool
var _horizontal: float
var _vertical: float
var _jump_held: bool
var _jump_pressed: bool
var _dash_pressed: bool


func _init(
	action_intent: Intent,
	utility_score: float,
	explanation: String,
	is_eligible: bool,
	horizontal_input: float = 0.0,
	vertical_input: float = 0.0,
	hold_jump: bool = false,
	press_jump: bool = false,
	press_dash: bool = false
) -> void:
	_intent = action_intent
	_intent_id = _intent_name(action_intent)
	_score = utility_score
	_reason = explanation
	_eligible = is_eligible
	_horizontal = clampf(horizontal_input, -1.0, 1.0)
	_vertical = clampf(vertical_input, -1.0, 1.0)
	_jump_held = hold_jump
	_jump_pressed = press_jump
	_dash_pressed = press_dash


func to_player_command() -> PlayerInputCommand:
	var command := PlayerInputCommand.new()
	command.horizontal = _horizontal
	command.vertical = _vertical
	if _jump_held:
		command.held_actions.append(PlayerActionCatalog.ACTION_JUMP)
	if _jump_pressed:
		command.just_pressed_actions.append(PlayerActionCatalog.ACTION_JUMP)
	if _dash_pressed:
		command.just_pressed_actions.append(PlayerActionCatalog.ACTION_DASH)
	return command


static func _intent_name(action_intent: Intent) -> String:
	match action_intent:
		Intent.WAIT:
			return "wait"
		Intent.RECOVER:
			return "recover"
		Intent.INTERCEPT:
			return "intercept"
		Intent.RETURN:
			return "return"
		Intent.JUMP_INTERCEPT:
			return "jump_intercept"
		Intent.DASH_INTERCEPT:
			return "dash_intercept"
	push_error("AI action has an unknown intent.")
	return ""
