class_name AIOpponentEstimate
extends RefCounted

var sample_count: int:
	get:
		return _sample_count
var movement_left_rate: float:
	get:
		return _movement_left_rate
var movement_idle_rate: float:
	get:
		return _movement_idle_rate
var movement_right_rate: float:
	get:
		return _movement_right_rate
var position_left_rate: float:
	get:
		return _position_left_rate
var position_center_rate: float:
	get:
		return _position_center_rate
var position_right_rate: float:
	get:
		return _position_right_rate
var jump_rate: float:
	get:
		return _jump_rate
var dash_rate: float:
	get:
		return _dash_rate
var balloon_response_rate: float:
	get:
		return _balloon_response_rate

var _sample_count: int
var _movement_left_rate: float
var _movement_idle_rate: float
var _movement_right_rate: float
var _position_left_rate: float
var _position_center_rate: float
var _position_right_rate: float
var _jump_rate: float
var _dash_rate: float
var _balloon_response_rate: float


func _init(
	count: int,
	movement_left: float,
	movement_idle: float,
	movement_right: float,
	position_left: float,
	position_center: float,
	position_right: float,
	jump: float,
	dash: float,
	balloon_response: float
) -> void:
	_sample_count = count
	_movement_left_rate = movement_left
	_movement_idle_rate = movement_idle
	_movement_right_rate = movement_right
	_position_left_rate = position_left
	_position_center_rate = position_center
	_position_right_rate = position_right
	_jump_rate = jump
	_dash_rate = dash
	_balloon_response_rate = balloon_response
