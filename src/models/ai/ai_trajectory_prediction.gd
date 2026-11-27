class_name AITrajectoryPrediction
extends RefCounted

enum Status { COMPLETE, UNCERTAIN, TRUNCATED, STATIONARY }

var positions: PackedVector2Array:
	get:
		return _positions.duplicate()
var sample_times: PackedFloat32Array:
	get:
		return _sample_times.duplicate()
var status: Status:
	get:
		return _status
var stop_reason: String:
	get:
		return _stop_reason
var physics_step_seconds: float:
	get:
		return _physics_step_seconds

var _positions: PackedVector2Array
var _sample_times: PackedFloat32Array
var _status: Status
var _stop_reason: String
var _physics_step_seconds: float


func _init(
	predicted_positions: PackedVector2Array,
	predicted_times: PackedFloat32Array,
	prediction_status: Status,
	reason: String,
	physics_step: float
) -> void:
	_positions = predicted_positions.duplicate()
	_sample_times = predicted_times.duplicate()
	_status = prediction_status
	_stop_reason = reason
	_physics_step_seconds = physics_step
