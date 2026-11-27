extends SceneTree

const ArenaCatalog = preload("res://src/resources/arena_catalog.tres")
const NavigationMap = preload("res://src/models/ai/ai_navigation_map.gd")
const NavigationSurface = preload("res://src/models/ai/ai_navigation_surface.gd")
var _failed: bool = false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var arenas := ArenaCatalog.get_valid_arenas()
	_assert(arenas.size() == 4, "expected four registered arenas")
	var built: Dictionary = {}
	for arena in arenas:
		var first = NavigationMap.build(arena)
		var second = NavigationMap.build(arena)
		_assert(first.available, "%s geometry extraction unavailable: %s" % [arena.id, first.extraction_errors])
		_assert(first.arena_id == arena.id, "%s map identity is incorrect" % arena.id)
		_assert(not first.surfaces.is_empty(), "%s has no support regions" % arena.id)
		_assert(first.surfaces.size() == second.surfaces.size(), "%s region count is unstable" % arena.id)
		for index in first.surfaces.size():
			var surface = first.surfaces[index]
			var matching = second.surfaces[index]
			_assert(not surface.id.is_empty(), "%s region id is empty" % arena.id)
			_assert(surface.id == matching.id, "%s region ids are unstable" % arena.id)
			_assert(surface.right > surface.left, "%s region has zero width" % surface.id)
			_assert(surface.id.begins_with("%s:" % arena.id), "%s region id has wrong arena prefix" % surface.id)
			_assert(surface.role in [NavigationSurface.Role.SOLID, NavigationSurface.Role.ONE_WAY], "%s has unknown support role" % surface.id)
		for transition in first.transitions:
			_assert(transition.validated, "%s has an unvalidated transition" % transition.id)
			_assert(first.get_surface_by_id(transition.from) != null, "%s has an invalid source" % transition.id)
			_assert(first.get_surface_by_id(transition.to) != null, "%s has an invalid destination" % transition.id)
			_assert(transition.action in ["walk", "jump", "climb", "drop"], "%s uses an unsupported movement type" % transition.id)
			var source = first.get_surface_by_id(transition.from)
			var destination = first.get_surface_by_id(transition.to)
			if transition.action == "jump":
				_assert(destination.top < source.top and source.top - destination.top <= 52.0 and minf(source.right, destination.right) > maxf(source.left, destination.left), "%s exceeds the controller jump envelope" % transition.id)
			if transition.action == "drop":
				_assert(source.role == NavigationSurface.Role.ONE_WAY and destination.top > source.top and destination.top - source.top <= 100.0, "%s is an invalid platform descent" % transition.id)
		built[arena.id] = first
	var flat = built["primary-flat"]
	var classic = built["classic"]
	var sky = built["sky-towers"]
	var hazard = built["hazard-arena"]
	_assert(flat.surfaces.size() == 1, "flat arena should expose one scoring surface")
	_assert(_count_role(classic, NavigationSurface.Role.ONE_WAY) > 0, "classic one-way surfaces were not extracted")
	_assert(_count_role(sky, NavigationSurface.Role.ONE_WAY) > 0, "sky towers one-way surfaces were not extracted")
	_assert(not classic.climbable_walls.is_empty(), "classic climbable geometry was not extracted")
	_assert(not sky.climbable_walls.is_empty(), "sky towers climbable geometry was not extracted")
	_assert(hazard.hazards.size() >= 2, "hazard arena spike/fan fields were not extracted")
	_assert(hazard.arena_id != sky.arena_id, "map identity was reused")
	_assert(classic.surfaces.size() > flat.surfaces.size(), "classic platform topology is incomplete")
	_assert(sky.surfaces.size() >= classic.surfaces.size(), "sky towers topology omitted registered surfaces")
	_assert(not classic.transitions.is_empty(), "classic has no validated same-height walk links")
	_assert(_count_action(classic, "jump") > 0 or _count_action(sky, "jump") > 0, "No conservative jump transitions were extracted")
	print("Navigation geometry extracted for all four arenas with deterministic region ids and typed surfaces.")
	quit(1 if _failed else 0)


func _count_role(navigation, role: int) -> int:
	var count := 0
	for surface in navigation.surfaces:
		if surface.role == role:
			count += 1
	return count


func _count_action(navigation, action: String) -> int:
	var count := 0
	for transition in navigation.transitions:
		if transition.action == action:
			count += 1
	return count


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
