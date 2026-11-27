class_name AITrajectoryPredictor
extends RefCounted

const DEFAULT_HORIZON_SECONDS := 0.75
const MAX_STEPS := 120
const MAX_COLLISION_RESULTS := 8
const DEFAULT_GRAVITY_VECTOR := Vector2(0.0, 1.0)
const DEFAULT_GRAVITY_STRENGTH := 980.0


static func predict(
	observation: AIObservation,
	balloon: BalloonController,
	horizon_seconds: float = DEFAULT_HORIZON_SECONDS,
	max_steps: int = MAX_STEPS
) -> AITrajectoryPrediction:
	if (
		observation == null
		or not is_instance_valid(balloon)
		or not balloon.is_inside_tree()
		or horizon_seconds <= 0.0
		or not is_finite(horizon_seconds)
		or max_steps < 1
		or max_steps > MAX_STEPS
	):
		push_error("Cannot predict a balloon trajectory from invalid input or an unbounded horizon.")
		return null
	var ticks_per_second := Engine.physics_ticks_per_second
	if ticks_per_second <= 0:
		push_error("Cannot predict a balloon trajectory without a valid physics tick rate.")
		return null
	var step_seconds := 1.0 / float(ticks_per_second)
	var requested_steps := ceili(horizon_seconds / step_seconds)
	var step_count := mini(requested_steps, max_steps)
	var positions := PackedVector2Array([observation.balloon_position])
	var sample_times := PackedFloat32Array([0.0])
	if observation.physics_tick != Engine.get_physics_frames():
		return AITrajectoryPrediction.new(
			positions,
			sample_times,
			AITrajectoryPrediction.Status.UNCERTAIN,
			"stale_observation",
			step_seconds
		)
	if observation.balloon_waiting_for_first_touch or observation.balloon_sleeping:
		for step_index in range(1, step_count + 1):
			positions.append(observation.balloon_position)
			sample_times.append(step_index * step_seconds)
		var stationary_status := (
			AITrajectoryPrediction.Status.TRUNCATED
			if requested_steps > step_count
			else AITrajectoryPrediction.Status.STATIONARY
		)
		var stationary_reason := (
			"step_limit"
			if stationary_status == AITrajectoryPrediction.Status.TRUNCATED
			else "balloon_inactive"
		)
		return AITrajectoryPrediction.new(
			positions,
			sample_times,
			stationary_status,
			stationary_reason,
			step_seconds
		)

	var position := observation.balloon_position
	var velocity := observation.balloon_velocity
	var gravity_vector: Vector2 = ProjectSettings.get_setting(
		"physics/2d/default_gravity_vector",
		DEFAULT_GRAVITY_VECTOR
	)
	var gravity_strength: float = float(ProjectSettings.get_setting(
		"physics/2d/default_gravity",
		DEFAULT_GRAVITY_STRENGTH
	))
	var space_state := balloon.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var projected_shape := CircleShape2D.new()
	projected_shape.radius = observation.balloon_collision_radius
	query.shape = projected_shape
	query.collision_mask = observation.balloon_collision_mask
	query.exclude = [balloon.get_rid()]
	query.collide_with_areas = false
	var ignored_trampoline_rids: Array[RID] = []
	var status := AITrajectoryPrediction.Status.COMPLETE
	var reason := ""

	for step_index in range(1, step_count + 1):
		var air_retention := 1.0 + maxf(observation.balloon_air_resistance, 0.0) * step_seconds
		var horizontal_retention := (
			1.0 + maxf(observation.balloon_horizontal_damping, 0.0) * step_seconds
		)
		velocity /= air_retention
		velocity.x /= horizontal_retention
		velocity.x = clampf(
			velocity.x,
			-observation.balloon_max_horizontal_speed,
			observation.balloon_max_horizontal_speed
		)
		velocity.y = clampf(
			velocity.y,
			-observation.balloon_max_hit_speed,
			observation.balloon_max_fall_speed
		)
		velocity += gravity_vector * gravity_strength * observation.balloon_gravity_scale * step_seconds
		var next_position := position + velocity * step_seconds
		if not observation.arena_playable_bounds.has_point(next_position):
			return AITrajectoryPrediction.new(
				positions,
				sample_times,
				AITrajectoryPrediction.Status.UNCERTAIN,
				"arena_bounds",
				step_seconds
			)

		query.transform = Transform2D(0.0, next_position)
		var collisions := space_state.intersect_shape(query, MAX_COLLISION_RESULTS)
		var active_ignored_rids: Array[RID] = []
		var blocking_collisions: Array[Dictionary] = []
		var trampoline_rids: Array[RID] = []
		for collision: Dictionary in collisions:
			var collider_rid: RID = collision.get("rid", RID())
			if ignored_trampoline_rids.has(collider_rid):
				active_ignored_rids.append(collider_rid)
				continue
			var collider: Object = collision.get("collider")
			if collider is Node and (collider as Node).is_in_group("trampoline"):
				if not trampoline_rids.has(collider_rid):
					trampoline_rids.append(collider_rid)
				continue
			blocking_collisions.append(collision)
		ignored_trampoline_rids = active_ignored_rids
		if not blocking_collisions.is_empty():
			status = AITrajectoryPrediction.Status.UNCERTAIN
			reason = "collision:%s" % _surface_role(blocking_collisions)
			break
		if not trampoline_rids.is_empty():
			velocity.y = -maxf(
				absf(velocity.y),
				observation.balloon_trampoline_rebound_speed
			)
			ignored_trampoline_rids.append_array(trampoline_rids)
			status = AITrajectoryPrediction.Status.UNCERTAIN
			if reason.is_empty():
				reason = "trampoline_bounce_estimate"
		position = next_position
		positions.append(position)
		sample_times.append(step_index * step_seconds)

	if status == AITrajectoryPrediction.Status.UNCERTAIN:
		return AITrajectoryPrediction.new(
			positions,
			sample_times,
			status,
			reason,
			step_seconds
		)

	var prediction_status := (
		AITrajectoryPrediction.Status.TRUNCATED
		if requested_steps > step_count
		else status
	)
	var prediction_reason := "step_limit" if prediction_status == AITrajectoryPrediction.Status.TRUNCATED else ""
	return AITrajectoryPrediction.new(
		positions,
		sample_times,
		prediction_status,
		prediction_reason,
		step_seconds
	)


static func _surface_role(collisions: Array[Dictionary]) -> String:
	var roles: Array[String] = []
	for collision: Dictionary in collisions:
		var collider: Object = collision.get("collider")
		if not collider is Node:
			roles.append("unknown")
			continue
		var node := collider as Node
		if node.is_in_group("scoring_ground"):
			roles.append("scoring_ground")
		elif node.is_in_group("trampoline"):
			roles.append("trampoline")
		elif node.is_in_group("one_way_platform"):
			roles.append("one_way_platform")
		elif node.is_in_group("players"):
			roles.append("player")
		else:
			roles.append("other")
	roles.sort()
	return ",".join(roles)
