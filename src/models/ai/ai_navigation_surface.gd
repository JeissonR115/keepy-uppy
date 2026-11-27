class_name AINavigationSurface
extends RefCounted

enum Role { SOLID, ONE_WAY }

var id: String = ""
var role: Role = Role.SOLID
var left: float = 0.0
var right: float = 0.0
var top: float = 0.0


func _init(surface_id: String, surface_role: Role, start_x: float, end_x: float, y: float) -> void:
	id = surface_id
	role = surface_role
	left = minf(start_x, end_x)
	right = maxf(start_x, end_x)
	top = y


func contains_x(x: float, tolerance: float = 1.0) -> bool:
	return x >= left - tolerance and x <= right + tolerance
