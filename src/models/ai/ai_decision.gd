class_name AIDecision
extends RefCounted

var selected_action: AIAction:
	get:
		return _selected_action
var candidates: Array[AIAction]:
	get:
		return _candidates.duplicate()
var navigation_route: Dictionary = {}

var _selected_action: AIAction
var _candidates: Array[AIAction]


func _init(selected: AIAction, evaluated_candidates: Array[AIAction]) -> void:
	_selected_action = selected
	_candidates = evaluated_candidates.duplicate()


func set_navigation_route(route: Dictionary) -> void:
	navigation_route = route.duplicate(true)
