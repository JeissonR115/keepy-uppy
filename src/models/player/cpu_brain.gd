class_name CPUBrain
extends RefCounted

enum State { INACTIVE, CPU_TURNO_PROPIO, CPU_TURNO_RIVAL }

var state: int = State.INACTIVE


func decide(_delta: float) -> CPUIntent:
	state = State.INACTIVE
	return CPUIntent.new()


func reset() -> void:
	state = State.INACTIVE


func set_balloon_contact_suppressed(player: PlayerController, suppressed: bool) -> void:
	player.cpu_balloon_contact_suppressed = suppressed
	var has_collision_exception := player.get_collision_exceptions().has(player.balloon)
	if suppressed and not has_collision_exception:
		player.add_collision_exception_with(player.balloon)
	elif not suppressed and has_collision_exception:
		player.remove_collision_exception_with(player.balloon)


func get_decision_snapshot() -> Variant:
	return null
