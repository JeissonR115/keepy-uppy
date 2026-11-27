class_name CPUBrain
extends RefCounted

enum State { INACTIVE, CPU_TURNO_PROPIO, CPU_TURNO_RIVAL }

const STATIONARY_BALLOON_SPEED_EPSILON := 0.5
const STATIONARY_BALLOON_DURATION := 0.5

var state: int = State.INACTIVE
var stationary_balloon_elapsed: float = 0.0
var stationary_balloon_target_active: bool = false


func decide(_delta: float) -> CPUIntent:
	state = State.INACTIVE
	return CPUIntent.new()


func reset() -> void:
	state = State.INACTIVE
	reset_stationary_balloon_tracking()


func update_stationary_balloon_tracking(
	balloon: BalloonController,
	delta: float,
	track_for_own_turn: bool,
) -> bool:
	if (
		not track_for_own_turn
		or balloon.linear_velocity.length() > STATIONARY_BALLOON_SPEED_EPSILON
	):
		reset_stationary_balloon_tracking()
		return false
	stationary_balloon_elapsed += maxf(delta, 0.0)
	stationary_balloon_target_active = (
		stationary_balloon_elapsed > STATIONARY_BALLOON_DURATION
	)
	return stationary_balloon_target_active


func reset_stationary_balloon_tracking() -> void:
	stationary_balloon_elapsed = 0.0
	stationary_balloon_target_active = false


func set_balloon_contact_suppressed(player: PlayerController, suppressed: bool) -> void:
	player.cpu_balloon_contact_suppressed = suppressed
	var has_collision_exception := player.get_collision_exceptions().has(player.balloon)
	if suppressed and not has_collision_exception:
		player.add_collision_exception_with(player.balloon)
	elif not suppressed and has_collision_exception:
		player.remove_collision_exception_with(player.balloon)


func get_decision_snapshot() -> Variant:
	return null
