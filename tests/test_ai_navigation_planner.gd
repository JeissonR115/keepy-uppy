extends SceneTree

const NavigationMap = preload("res://src/models/ai/ai_navigation_map.gd")
const NavigationSurface = preload("res://src/models/ai/ai_navigation_surface.gd")
const Planner = preload("res://src/models/ai/ai_navigation_planner.gd")
var _failed: bool = false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _surface(id: String, x: float, y: float = 100.0) -> AINavigationSurface:
	return NavigationSurface.new(id, NavigationSurface.Role.SOLID, x, x + 16.0, y)


func _edge(id: String, source: String, destination: String, action: String, distance: float, extra: Dictionary = {}) -> Dictionary:
	var result := {
		"id": id,
		"from": source,
		"to": destination,
		"action": action,
		"estimated_distance": distance,
		"validated": true,
	}
	for key in extra:
		result[key] = extra[key]
	return result


func _run() -> void:
	var map := NavigationMap.new()
	map.available = true
	map.arena_id = "planner-fixture"
	map.surfaces = [
		_surface("a", 0.0),
		_surface("b", 32.0),
		_surface("c", 64.0),
		_surface("d", 96.0),
		_surface("e", 128.0),
	]
	map.transitions = [
		_edge("a-b", "a", "b", "walk", 10.0),
		_edge("b-d", "b", "d", "walk", 10.0),
		_edge("a-c", "a", "c", "walk", 20.0),
		_edge("c-d", "c", "d", "walk", 20.0),
		_edge("d-e-dash", "d", "e", "dash", 5.0),
	]
	var normal := Planner.plan(map, Vector2(8.0, 100.0), Vector2(136.0, 100.0), {"speed_multiplier": 1.0, "dash_available": false})
	_check(not normal.reachable, "Route used a dash while dash resource was unavailable.")
	var with_dash := Planner.plan(map, Vector2(8.0, 100.0), Vector2(136.0, 100.0), {"speed_multiplier": 1.0, "dash_available": true})
	_check(with_dash.reachable and with_dash.surface_ids == ["a", "b", "d", "e"], "Dijkstra did not select the lower-cost route.")
	var repeated := Planner.plan(map, Vector2(8.0, 100.0), Vector2(136.0, 100.0), {"speed_multiplier": 1.0, "dash_available": true})
	_check(with_dash.surface_ids == repeated.surface_ids, "Route tie-breaking is unstable.")
	var recovered_route := Planner.plan(
		map,
		Vector2(8.0, 100.0),
		Vector2(104.0, 100.0),
		{"invalid_edge_ids": {"a-b": true}}
	)
	_check(recovered_route.surface_ids == ["a", "c", "d"], "Planner did not replan around a temporarily blocked edge.")
	var hazard_route := Planner.plan(
		map,
		Vector2(8.0, 100.0),
		Vector2(104.0, 100.0),
		{"hazard_penalty": 20.0, "hazards": [{"role": "spike", "position": Vector2(40.0, 100.0)}]}
	)
	_check(hazard_route.surface_ids == ["a", "c", "d"], "Planner ignored a hazardous shorter route.")
	var no_route_map := NavigationMap.new()
	no_route_map.available = true
	no_route_map.surfaces = [_surface("left", 0.0), _surface("right", 1000.0)]
	var unreachable := Planner.plan(no_route_map, Vector2(8.0, 100.0), Vector2(1008.0, 100.0))
	_check(not unreachable.reachable and unreachable.reason == "no_validated_route", "Disconnected regions were treated as reachable.")
	var climb_map := NavigationMap.new()
	climb_map.available = true
	climb_map.surfaces = [_surface("bottom", 0.0), _surface("top", 0.0, 20.0)]
	climb_map.transitions = [_edge("climb", "bottom", "top", "climb", 40.0, {"stamina_cost": 30.0})]
	var no_stamina := Planner.plan(climb_map, Vector2(8, 100), Vector2(8, 20), {"climb_stamina": 20.0})
	_check(not no_stamina.reachable, "Planner used a climb route without enough stamina.")
	var enough_stamina := Planner.plan(climb_map, Vector2(8, 100), Vector2(8, 20), {"climb_stamina": 40.0})
	_check(enough_stamina.reachable, "Planner rejected a climb route with enough stamina.")
	var current := Vector2(10.0, 100.0)
	var target := Vector2(30.0, 40.0)
	var jump_command := Planner.command_for_transition({"action": "jump"}, current, target)
	_check(jump_command.horizontal == 1.0 and jump_command.held_actions.has(PlayerActionCatalog.ACTION_JUMP) and jump_command.just_pressed_actions.has(PlayerActionCatalog.ACTION_JUMP), "Jump route did not create typed jump edge/hold intent.")
	var climb_command := Planner.command_for_transition({"action": "climb"}, current, target)
	_check(climb_command.held_actions.has(PlayerActionCatalog.ACTION_GRAB) and climb_command.vertical == -1.0, "Climb route did not create grab/vertical intent.")
	var drop_command := Planner.command_for_transition({"action": "drop"}, current, target)
	_check(drop_command.vertical == 1.0 and drop_command.just_pressed_actions.has(PlayerActionCatalog.ACTION_JUMP), "Drop route did not create jump-plus-down intent.")
	var dash_command := Planner.command_for_transition({"action": "dash"}, current, target)
	_check(dash_command.just_pressed_actions.has(PlayerActionCatalog.ACTION_DASH), "Dash route did not create a one-shot dash edge.")
	print("Route search, hazard costs, movement resources, unreachable regions, and deterministic paths verified.")
	quit(1 if _failed else 0)
