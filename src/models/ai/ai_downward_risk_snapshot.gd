class_name AIDownwardRiskSnapshot
extends RefCounted

var controlled_player_warning_active: bool:
	get:
		return _controlled_player_warning_active
var prior_consecutive_fault_count: int:
	get:
		return _prior_consecutive_fault_count
var future_contact_result_is_estimate: bool:
	get:
		return true

var _controlled_player_warning_active: bool
var _prior_consecutive_fault_count: int


func _init(warning_active: bool, prior_fault_count: int) -> void:
	_controlled_player_warning_active = warning_active
	_prior_consecutive_fault_count = maxi(prior_fault_count, 0)
