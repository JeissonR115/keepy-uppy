class_name AIPathProgressTracker
extends RefCounted

const STALL_DECISION_LIMIT := 12
const REVALIDATE_AFTER_DECISIONS := 40
const MIN_PROGRESS_PIXELS := 1.5

var active_edge_id: String = ""
var active_target: Vector2 = Vector2.ZERO
var best_target_distance: float = INF
var stalled_decisions: int = 0
var invalid_until_decision: Dictionary = {}


func observe(edge_id: String, position: Vector2, target: Vector2, decision_index: int) -> bool:
	if edge_id.is_empty():
		clear_active_edge()
		return false
	if edge_id != active_edge_id or target.distance_to(active_target) > 1.0:
		active_edge_id = edge_id
		active_target = target
		best_target_distance = position.distance_to(target)
		stalled_decisions = 0
		return false
	var distance := position.distance_to(target)
	if distance <= best_target_distance - MIN_PROGRESS_PIXELS:
		best_target_distance = distance
		stalled_decisions = 0
	else:
		stalled_decisions += 1
	if stalled_decisions < STALL_DECISION_LIMIT:
		return false
	invalid_until_decision[edge_id] = decision_index + REVALIDATE_AFTER_DECISIONS
	clear_active_edge()
	return true


func is_invalid(edge_id: String, decision_index: int) -> bool:
	if not invalid_until_decision.has(edge_id):
		return false
	if decision_index >= int(invalid_until_decision[edge_id]):
		invalid_until_decision.erase(edge_id)
		return false
	return true


func invalid_edges(decision_index: int) -> Dictionary:
	var result: Dictionary = {}
	for edge_id in invalid_until_decision.keys():
		if is_invalid(String(edge_id), decision_index):
			result[edge_id] = true
	return result


func clear_active_edge() -> void:
	active_edge_id = ""
	active_target = Vector2.ZERO
	best_target_distance = INF
	stalled_decisions = 0


func reset() -> void:
	clear_active_edge()
	invalid_until_decision.clear()
