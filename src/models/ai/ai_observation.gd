class_name AIObservation
extends RefCounted

const SCHEMA_VERSION := 2
const NO_PLAYER_ID := "none"
const SERIALIZED_FIELDS := [
	"schema_version",
	"physics_tick",
	"controlled_player_id",
	"player_1_position",
	"player_1_velocity",
	"player_1_facing_direction",
	"player_1_movement_state",
	"player_1_is_on_floor",
	"player_1_is_dashing",
	"player_1_dash_direction",
	"player_1_dash_available",
	"player_1_dash_cooldown_timer",
	"player_1_jump_input_blocked_until_release",
	"player_1_climb_stamina",
	"player_1_arena_speed_multiplier",
	"player_2_position",
	"player_2_velocity",
	"player_2_facing_direction",
	"player_2_movement_state",
	"player_2_is_on_floor",
	"player_2_is_dashing",
	"player_2_dash_direction",
	"player_2_dash_available",
	"player_2_dash_cooldown_timer",
	"player_2_jump_input_blocked_until_release",
	"player_2_climb_stamina",
	"player_2_arena_speed_multiplier",
	"balloon_position",
	"balloon_velocity",
	"balloon_angular_velocity",
	"balloon_gravity_scale",
	"balloon_sleeping",
	"balloon_waiting_for_first_touch",
	"balloon_player_contacts_armed",
	"balloon_gravity_strength",
	"balloon_air_resistance",
	"balloon_horizontal_damping",
	"balloon_max_horizontal_speed",
	"balloon_max_fall_speed",
	"balloon_max_hit_speed",
	"balloon_collision_radius",
	"balloon_collision_mask",
	"balloon_trampoline_rebound_speed",
	"match_state",
	"match_mode",
	"accepting_gameplay_input",
	"expected_balloon_player_id",
	"round_server_id",
	"next_server_id",
	"last_valid_toucher_id",
	"priority_player_id",
	"player_1_score",
	"player_2_score",
	"player_1_sets",
	"player_2_sets",
	"round_number",
	"round_has_valid_contact",
	"target_score",
	"sets_to_win",
	"arena_id",
	"arena_playable_bounds",
	"arena_safe_margin",
	"arena_player_1_spawn",
	"arena_player_2_spawn",
	"arena_player_speed_multiplier",
	"arena_balloon_gravity_scale_multiplier",
	"arena_balloon_speed_multiplier",
]

var schema_version: int:
	get:
		return _schema_version
var physics_tick: int:
	get:
		return _physics_tick
var controlled_player_id: String:
	get:
		return _controlled_player_id

var player_1_position: Vector2:
	get:
		return _player_1_position
var player_1_velocity: Vector2:
	get:
		return _player_1_velocity
var player_1_facing_direction: Vector2:
	get:
		return _player_1_facing_direction
var player_1_movement_state: String:
	get:
		return _player_1_movement_state
var player_1_is_on_floor: bool:
	get:
		return _player_1_is_on_floor
var player_1_is_dashing: bool:
	get:
		return _player_1_is_dashing
var player_1_dash_direction: Vector2:
	get:
		return _player_1_dash_direction
var player_1_dash_available: bool:
	get:
		return _player_1_dash_available
var player_1_dash_cooldown_timer: float:
	get:
		return _player_1_dash_cooldown_timer
var player_1_jump_input_blocked_until_release: bool:
	get:
		return _player_1_jump_input_blocked_until_release
var player_1_climb_stamina: float:
	get:
		return _player_1_climb_stamina
var player_1_arena_speed_multiplier: float:
	get:
		return _player_1_arena_speed_multiplier

var player_2_position: Vector2:
	get:
		return _player_2_position
var player_2_velocity: Vector2:
	get:
		return _player_2_velocity
var player_2_facing_direction: Vector2:
	get:
		return _player_2_facing_direction
var player_2_movement_state: String:
	get:
		return _player_2_movement_state
var player_2_is_on_floor: bool:
	get:
		return _player_2_is_on_floor
var player_2_is_dashing: bool:
	get:
		return _player_2_is_dashing
var player_2_dash_direction: Vector2:
	get:
		return _player_2_dash_direction
var player_2_dash_available: bool:
	get:
		return _player_2_dash_available
var player_2_dash_cooldown_timer: float:
	get:
		return _player_2_dash_cooldown_timer
var player_2_jump_input_blocked_until_release: bool:
	get:
		return _player_2_jump_input_blocked_until_release
var player_2_climb_stamina: float:
	get:
		return _player_2_climb_stamina
var player_2_arena_speed_multiplier: float:
	get:
		return _player_2_arena_speed_multiplier

var balloon_position: Vector2:
	get:
		return _balloon_position
var balloon_velocity: Vector2:
	get:
		return _balloon_velocity
var balloon_angular_velocity: float:
	get:
		return _balloon_angular_velocity
var balloon_gravity_scale: float:
	get:
		return _balloon_gravity_scale
var balloon_sleeping: bool:
	get:
		return _balloon_sleeping
var balloon_waiting_for_first_touch: bool:
	get:
		return _balloon_waiting_for_first_touch
var balloon_player_contacts_armed: bool:
	get:
		return _balloon_player_contacts_armed
var balloon_gravity_strength: float:
	get:
		return _balloon_gravity_strength
var balloon_air_resistance: float:
	get:
		return _balloon_air_resistance
var balloon_horizontal_damping: float:
	get:
		return _balloon_horizontal_damping
var balloon_max_horizontal_speed: float:
	get:
		return _balloon_max_horizontal_speed
var balloon_max_fall_speed: float:
	get:
		return _balloon_max_fall_speed
var balloon_max_hit_speed: float:
	get:
		return _balloon_max_hit_speed
var balloon_collision_radius: float:
	get:
		return _balloon_collision_radius
var balloon_collision_mask: int:
	get:
		return _balloon_collision_mask
var balloon_trampoline_rebound_speed: float:
	get:
		return _balloon_trampoline_rebound_speed

var match_state: String:
	get:
		return _match_state
var match_mode: String:
	get:
		return _match_mode
var accepting_gameplay_input: bool:
	get:
		return _accepting_gameplay_input
var expected_balloon_player_id: String:
	get:
		return _expected_balloon_player_id
var round_server_id: String:
	get:
		return _round_server_id
var next_server_id: String:
	get:
		return _next_server_id
var last_valid_toucher_id: String:
	get:
		return _last_valid_toucher_id
var priority_player_id: String:
	get:
		return _priority_player_id
var player_1_score: int:
	get:
		return _player_1_score
var player_2_score: int:
	get:
		return _player_2_score
var player_1_sets: int:
	get:
		return _player_1_sets
var player_2_sets: int:
	get:
		return _player_2_sets
var round_number: int:
	get:
		return _round_number
var round_has_valid_contact: bool:
	get:
		return _round_has_valid_contact
var target_score: int:
	get:
		return _target_score
var sets_to_win: int:
	get:
		return _sets_to_win

var arena_id: String:
	get:
		return _arena_id
var arena_playable_bounds: Rect2:
	get:
		return _arena_playable_bounds
var arena_safe_margin: Vector2:
	get:
		return _arena_safe_margin
var arena_player_1_spawn: Vector2:
	get:
		return _arena_player_1_spawn
var arena_player_2_spawn: Vector2:
	get:
		return _arena_player_2_spawn
var arena_player_speed_multiplier: float:
	get:
		return _arena_player_speed_multiplier
var arena_balloon_gravity_scale_multiplier: float:
	get:
		return _arena_balloon_gravity_scale_multiplier
var arena_balloon_speed_multiplier: float:
	get:
		return _arena_balloon_speed_multiplier

var _schema_version: int
var _physics_tick: int
var _controlled_player_id: String
var _player_1_position: Vector2
var _player_1_velocity: Vector2
var _player_1_facing_direction: Vector2
var _player_1_movement_state: String
var _player_1_is_on_floor: bool
var _player_1_is_dashing: bool
var _player_1_dash_direction: Vector2
var _player_1_dash_available: bool
var _player_1_dash_cooldown_timer: float
var _player_1_jump_input_blocked_until_release: bool
var _player_1_climb_stamina: float
var _player_1_arena_speed_multiplier: float
var _player_2_position: Vector2
var _player_2_velocity: Vector2
var _player_2_facing_direction: Vector2
var _player_2_movement_state: String
var _player_2_is_on_floor: bool
var _player_2_is_dashing: bool
var _player_2_dash_direction: Vector2
var _player_2_dash_available: bool
var _player_2_dash_cooldown_timer: float
var _player_2_jump_input_blocked_until_release: bool
var _player_2_climb_stamina: float
var _player_2_arena_speed_multiplier: float
var _balloon_position: Vector2
var _balloon_velocity: Vector2
var _balloon_angular_velocity: float
var _balloon_gravity_scale: float
var _balloon_sleeping: bool
var _balloon_waiting_for_first_touch: bool
var _balloon_player_contacts_armed: bool
var _balloon_gravity_strength: float
var _balloon_air_resistance: float
var _balloon_horizontal_damping: float
var _balloon_max_horizontal_speed: float
var _balloon_max_fall_speed: float
var _balloon_max_hit_speed: float
var _balloon_collision_radius: float
var _balloon_collision_mask: int
var _balloon_trampoline_rebound_speed: float
var _match_state: String
var _match_mode: String
var _accepting_gameplay_input: bool
var _expected_balloon_player_id: String
var _round_server_id: String
var _next_server_id: String
var _last_valid_toucher_id: String
var _priority_player_id: String
var _player_1_score: int
var _player_2_score: int
var _player_1_sets: int
var _player_2_sets: int
var _round_number: int
var _round_has_valid_contact: bool
var _target_score: int
var _sets_to_win: int
var _arena_id: String
var _arena_playable_bounds: Rect2
var _arena_safe_margin: Vector2
var _arena_player_1_spawn: Vector2
var _arena_player_2_spawn: Vector2
var _arena_player_speed_multiplier: float
var _arena_balloon_gravity_scale_multiplier: float
var _arena_balloon_speed_multiplier: float


static func capture(
	player_1: PlayerController,
	player_2: PlayerController,
	balloon: BalloonController,
	match_manager: MatchManager,
	arena: ArenaData,
	controlled_player_id: String = PlayerActionCatalog.PLAYER_TWO_PREFIX
) -> AIObservation:
	if (
		not is_instance_valid(player_1)
		or not is_instance_valid(player_2)
		or not is_instance_valid(balloon)
		or not is_instance_valid(match_manager)
		or not is_instance_valid(arena)
		or not [
			PlayerActionCatalog.PLAYER_ONE_PREFIX,
			PlayerActionCatalog.PLAYER_TWO_PREFIX,
		].has(controlled_player_id)
		or match_manager.player_1 != player_1
		or match_manager.player_2 != player_2
	):
		push_error("Cannot capture an AI observation from incomplete or mismatched game owners.")
		return null

	var expected_player_id := _stable_player_id(
		match_manager.expected_balloon_player, match_manager
	)
	var round_server_id := _stable_player_id(match_manager.round_server, match_manager)
	var next_server_id := _stable_player_id(match_manager.next_server, match_manager)
	var last_valid_toucher_id := _stable_player_id(match_manager.last_valid_toucher, match_manager)
	var priority_player_id := _stable_player_id(match_manager.priority_player, match_manager)
	var match_state_name := _match_state_name(match_manager.match_state)
	var match_mode_name := _match_mode_name(match_manager.match_mode)
	var player_1_movement_state_name := _movement_state_name(player_1.movement_state)
	var player_2_movement_state_name := _movement_state_name(player_2.movement_state)
	if (
		expected_player_id.is_empty()
		or round_server_id.is_empty()
		or next_server_id.is_empty()
		or last_valid_toucher_id.is_empty()
		or priority_player_id.is_empty()
		or match_state_name.is_empty()
		or match_mode_name.is_empty()
		or player_1_movement_state_name.is_empty()
		or player_2_movement_state_name.is_empty()
	):
		return null
	return AIObservation.new(
		player_1, player_2, balloon, match_manager, arena,
		expected_player_id, round_server_id, next_server_id, last_valid_toucher_id,
		priority_player_id, match_state_name, match_mode_name,
		player_1_movement_state_name, player_2_movement_state_name,
		controlled_player_id
	)


func _init(
	player_1: PlayerController,
	player_2: PlayerController,
	balloon: BalloonController,
	match_manager: MatchManager,
	arena: ArenaData,
	expected_player_id: String,
	round_server_id: String,
	next_server_id: String,
	last_valid_toucher_id: String,
	priority_player_id: String,
	match_state_name: String,
	match_mode_name: String,
	player_1_movement_state_name: String,
	player_2_movement_state_name: String,
	controlled_player_id: String
) -> void:
	_schema_version = SCHEMA_VERSION
	_physics_tick = Engine.get_physics_frames()
	_controlled_player_id = controlled_player_id
	_player_1_position = player_1.global_position
	_player_1_velocity = player_1.velocity
	_player_1_facing_direction = player_1.facing_direction
	_player_1_movement_state = player_1_movement_state_name
	_player_1_is_on_floor = player_1.is_on_floor()
	_player_1_is_dashing = player_1.is_dashing
	_player_1_dash_direction = player_1.dash_direction
	_player_1_dash_available = player_1.dash_available
	_player_1_dash_cooldown_timer = player_1.dash_cooldown_timer
	_player_1_jump_input_blocked_until_release = player_1.jump_input_blocked_until_release
	_player_1_climb_stamina = player_1.climb_stamina
	_player_1_arena_speed_multiplier = player_1.arena_speed_multiplier
	_player_2_position = player_2.global_position
	_player_2_velocity = player_2.velocity
	_player_2_facing_direction = player_2.facing_direction
	_player_2_movement_state = player_2_movement_state_name
	_player_2_is_on_floor = player_2.is_on_floor()
	_player_2_is_dashing = player_2.is_dashing
	_player_2_dash_direction = player_2.dash_direction
	_player_2_dash_available = player_2.dash_available
	_player_2_dash_cooldown_timer = player_2.dash_cooldown_timer
	_player_2_jump_input_blocked_until_release = player_2.jump_input_blocked_until_release
	_player_2_climb_stamina = player_2.climb_stamina
	_player_2_arena_speed_multiplier = player_2.arena_speed_multiplier
	_balloon_position = balloon.global_position
	_balloon_velocity = balloon.linear_velocity
	_balloon_angular_velocity = balloon.angular_velocity
	_balloon_gravity_scale = balloon.gravity_scale
	_balloon_sleeping = balloon.sleeping
	_balloon_waiting_for_first_touch = balloon.waiting_for_first_touch
	_balloon_player_contacts_armed = balloon.player_contacts_armed
	_balloon_gravity_strength = balloon.gravity_strength
	_balloon_air_resistance = balloon.air_resistance
	_balloon_horizontal_damping = balloon.horizontal_damping
	_balloon_max_horizontal_speed = balloon.max_horizontal_speed
	_balloon_max_fall_speed = balloon.max_fall_speed
	_balloon_max_hit_speed = balloon.max_hit_speed
	_balloon_collision_radius = balloon.balloon_collision_radius
	_balloon_collision_mask = balloon.collision_mask
	_balloon_trampoline_rebound_speed = balloon.trampoline_rebound_speed
	_match_state = match_state_name
	_match_mode = match_mode_name
	_accepting_gameplay_input = match_manager.accepting_gameplay_input
	_expected_balloon_player_id = expected_player_id
	_round_server_id = round_server_id
	_next_server_id = next_server_id
	_last_valid_toucher_id = last_valid_toucher_id
	_priority_player_id = priority_player_id
	_player_1_score = match_manager.player_1_score
	_player_2_score = match_manager.player_2_score
	_player_1_sets = match_manager.player_1_sets
	_player_2_sets = match_manager.player_2_sets
	_round_number = match_manager.round_number
	_round_has_valid_contact = match_manager.round_has_valid_contact
	_target_score = match_manager.target_score
	_sets_to_win = match_manager.sets_to_win
	_arena_id = arena.id
	_arena_playable_bounds = arena.playable_bounds
	_arena_safe_margin = arena.safe_margin
	_arena_player_1_spawn = arena.player_1_spawn
	_arena_player_2_spawn = arena.player_2_spawn
	_arena_player_speed_multiplier = arena.player_speed_multiplier
	_arena_balloon_gravity_scale_multiplier = arena.balloon_gravity_scale_multiplier
	_arena_balloon_speed_multiplier = arena.balloon_speed_multiplier


func to_dictionary() -> Dictionary:
	return {
		"schema_version": schema_version,
		"physics_tick": physics_tick,
		"controlled_player_id": controlled_player_id,
		"player_1_position": _vector_to_array(player_1_position),
		"player_1_velocity": _vector_to_array(player_1_velocity),
		"player_1_facing_direction": _vector_to_array(player_1_facing_direction),
		"player_1_movement_state": player_1_movement_state,
		"player_1_is_on_floor": player_1_is_on_floor,
		"player_1_is_dashing": player_1_is_dashing,
		"player_1_dash_direction": _vector_to_array(player_1_dash_direction),
		"player_1_dash_available": player_1_dash_available,
		"player_1_dash_cooldown_timer": player_1_dash_cooldown_timer,
		"player_1_jump_input_blocked_until_release": player_1_jump_input_blocked_until_release,
		"player_1_climb_stamina": player_1_climb_stamina,
		"player_1_arena_speed_multiplier": player_1_arena_speed_multiplier,
		"player_2_position": _vector_to_array(player_2_position),
		"player_2_velocity": _vector_to_array(player_2_velocity),
		"player_2_facing_direction": _vector_to_array(player_2_facing_direction),
		"player_2_movement_state": player_2_movement_state,
		"player_2_is_on_floor": player_2_is_on_floor,
		"player_2_is_dashing": player_2_is_dashing,
		"player_2_dash_direction": _vector_to_array(player_2_dash_direction),
		"player_2_dash_available": player_2_dash_available,
		"player_2_dash_cooldown_timer": player_2_dash_cooldown_timer,
		"player_2_jump_input_blocked_until_release": player_2_jump_input_blocked_until_release,
		"player_2_climb_stamina": player_2_climb_stamina,
		"player_2_arena_speed_multiplier": player_2_arena_speed_multiplier,
		"balloon_position": _vector_to_array(balloon_position),
		"balloon_velocity": _vector_to_array(balloon_velocity),
		"balloon_angular_velocity": balloon_angular_velocity,
		"balloon_gravity_scale": balloon_gravity_scale,
		"balloon_sleeping": balloon_sleeping,
		"balloon_waiting_for_first_touch": balloon_waiting_for_first_touch,
		"balloon_player_contacts_armed": balloon_player_contacts_armed,
		"balloon_gravity_strength": balloon_gravity_strength,
		"balloon_air_resistance": balloon_air_resistance,
		"balloon_horizontal_damping": balloon_horizontal_damping,
		"balloon_max_horizontal_speed": balloon_max_horizontal_speed,
		"balloon_max_fall_speed": balloon_max_fall_speed,
		"balloon_max_hit_speed": balloon_max_hit_speed,
		"balloon_collision_radius": balloon_collision_radius,
		"balloon_collision_mask": balloon_collision_mask,
		"balloon_trampoline_rebound_speed": balloon_trampoline_rebound_speed,
		"match_state": match_state,
		"match_mode": match_mode,
		"accepting_gameplay_input": accepting_gameplay_input,
		"expected_balloon_player_id": expected_balloon_player_id,
		"round_server_id": round_server_id,
		"next_server_id": next_server_id,
		"last_valid_toucher_id": last_valid_toucher_id,
		"priority_player_id": priority_player_id,
		"player_1_score": player_1_score,
		"player_2_score": player_2_score,
		"player_1_sets": player_1_sets,
		"player_2_sets": player_2_sets,
		"round_number": round_number,
		"round_has_valid_contact": round_has_valid_contact,
		"target_score": target_score,
		"sets_to_win": sets_to_win,
		"arena_id": arena_id,
		"arena_playable_bounds": _rect_to_array(arena_playable_bounds),
		"arena_safe_margin": _vector_to_array(arena_safe_margin),
		"arena_player_1_spawn": _vector_to_array(arena_player_1_spawn),
		"arena_player_2_spawn": _vector_to_array(arena_player_2_spawn),
		"arena_player_speed_multiplier": arena_player_speed_multiplier,
		"arena_balloon_gravity_scale_multiplier": arena_balloon_gravity_scale_multiplier,
		"arena_balloon_speed_multiplier": arena_balloon_speed_multiplier,
	}


static func _vector_to_array(value: Vector2) -> Array[float]:
	return [value.x, value.y]


static func _rect_to_array(value: Rect2) -> Array[float]:
	return [value.position.x, value.position.y, value.size.x, value.size.y]


static func _stable_player_id(player: CharacterBody2D, match_manager: MatchManager) -> String:
	if not is_instance_valid(player):
		return NO_PLAYER_ID
	if player == match_manager.player_1:
		return PlayerActionCatalog.PLAYER_ONE_PREFIX
	if player == match_manager.player_2:
		return PlayerActionCatalog.PLAYER_TWO_PREFIX
	push_error("AI observation encountered a player outside the active match.")
	return ""


static func _movement_state_name(state: PlayerController.MovementState) -> String:
	match state:
		PlayerController.MovementState.NORMAL:
			return "normal"
		PlayerController.MovementState.DASH:
			return "dash"
		PlayerController.MovementState.CLIMB:
			return "climb"
	push_error("AI observation encountered an unknown player movement state.")
	return ""


static func _match_state_name(state: MatchManager.MatchState) -> String:
	match state:
		MatchManager.MatchState.SETTING_UP:
			return "setting_up"
		MatchManager.MatchState.ACTIVE:
			return "active"
		MatchManager.MatchState.ROUND_OVER:
			return "round_over"
		MatchManager.MatchState.COMPLETE:
			return "complete"
	push_error("AI observation encountered an unknown match state.")
	return ""


static func _match_mode_name(mode: MatchManager.MatchMode) -> String:
	match mode:
		MatchManager.MatchMode.LOCAL_TWO_PLAYER:
			return "local_two_player"
		MatchManager.MatchMode.HUMAN_VS_AI:
			return "human_vs_ai"
		MatchManager.MatchMode.OFFLINE_EPISODE:
			return "offline_episode"
	push_error("AI observation encountered an unknown match mode.")
	return ""
