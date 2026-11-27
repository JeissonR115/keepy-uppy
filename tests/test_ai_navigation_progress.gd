extends SceneTree

const Tracker = preload("res://src/models/ai/ai_path_progress_tracker.gd")
const NavigationMap = preload("res://src/models/ai/ai_navigation_map.gd")
const NavigationSurface = preload("res://src/models/ai/ai_navigation_surface.gd")
const Planner = preload("res://src/models/ai/ai_navigation_planner.gd")

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _edge(id: String, source: String, destination: String, distance: float) -> Dictionary:
	return {
		"id": id,
		"from": source,
		"to": destination,
		"action": "walk",
		"estimated_distance": distance,
		"validated": true,
	}


func _run() -> void:
	var tracker := Tracker.new()
	var target := Vector2(100.0, 40.0)
	_expect(not tracker.observe("edge-a", Vector2.ZERO, target, 0), "Initial edge observation stalled immediately.")
	for decision_index in range(1, Tracker.STALL_DECISION_LIMIT):
		_expect(not tracker.observe("edge-a", Vector2.ZERO, target, decision_index), "Stall limit was not bounded.")
	var invalidated := tracker.observe("edge-a", Vector2.ZERO, target, Tracker.STALL_DECISION_LIMIT)
	_expect(invalidated, "Ineffective edge did not trigger invalidation.")
	_expect(tracker.is_invalid("edge-a", Tracker.STALL_DECISION_LIMIT + 1), "Invalid edge was not held during cooldown.")
	var navigation := NavigationMap.new()
	navigation.available = true
	navigation.surfaces = [
		NavigationSurface.new("start", NavigationSurface.Role.SOLID, 0.0, 16.0, 100.0),
		NavigationSurface.new("stalled", NavigationSurface.Role.SOLID, 32.0, 48.0, 100.0),
		NavigationSurface.new("alternate", NavigationSurface.Role.SOLID, 64.0, 80.0, 100.0),
		NavigationSurface.new("goal", NavigationSurface.Role.SOLID, 96.0, 112.0, 100.0),
	]
	navigation.transitions = [
		_edge("edge-a", "start", "stalled", 8.0),
		_edge("edge-c", "stalled", "goal", 8.0),
		_edge("edge-b", "start", "alternate", 40.0),
		_edge("edge-d", "alternate", "goal", 40.0),
	]
	var original_route := Planner.plan(navigation, Vector2(8.0, 100.0), Vector2(104.0, 100.0))
	var invalid_edges := tracker.invalid_edges(Tracker.STALL_DECISION_LIMIT + 1)
	var replanned_route := Planner.plan(
		navigation,
		Vector2(8.0, 100.0),
		Vector2(104.0, 100.0),
		{"invalid_edge_ids": invalid_edges}
	)
	_expect(
		original_route.transitions[0].id == "edge-a"
		and invalid_edges.has("edge-a")
		and replanned_route.transitions[0].id == "edge-b",
		"Stalled transition remained selected instead of replanning through the alternate route."
	)
	_expect(not tracker.is_invalid("edge-a", Tracker.STALL_DECISION_LIMIT + Tracker.REVALIDATE_AFTER_DECISIONS), "Invalid edge did not become eligible for later revalidation.")
	tracker.observe("edge-b", Vector2.ZERO, target, 100)
	_expect(not tracker.observe("edge-b", Vector2(4.0, 0.0), target, 101), "Recovered progress did not clear the stall counter.")
	tracker.reset()
	_expect(tracker.invalid_edges(1000).is_empty() and tracker.active_edge_id.is_empty(), "Route reset retained stale progress or invalidations.")
	print("Bounded route stall detection, alternate-route replanning, edge cooldown, progress recovery, and reset verified.")
	quit(1 if _failed else 0)
