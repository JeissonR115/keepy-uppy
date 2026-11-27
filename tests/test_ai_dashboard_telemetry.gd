extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var main_scene: Node = load("res://src/scenes/main/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame

	var arena: Node = main_scene.get_node("Arena")
	var observation := AIObservation.capture(
		arena.get_node("Player1"),
		arena.get_node("Player2"),
		arena.get_node("Balloon"),
		arena.get_node("MatchManager"),
		arena.get_node("LevelManager").get_selected_arena()
	)
	if not _expect(observation != null, "Dashboard test requires a valid game observation."):
		return

	var selected := AIAction.new(
		AIAction.Intent.INTERCEPT,
		63.5,
		"approach_nearest_predicted_balloon_point",
		true,
		-1.0
	)
	var candidates: Array[AIAction] = [
		selected,
		AIAction.new(AIAction.Intent.WAIT, 0.0, "hold_position", true),
		AIAction.new(AIAction.Intent.RECOVER, 15.0, "recover_safe_space", true),
		AIAction.new(AIAction.Intent.RETURN, 63.5, "attack opportunity", true),
		AIAction.new(AIAction.Intent.JUMP_INTERCEPT, 20.0, "jump only when needed", false),
		AIAction.new(AIAction.Intent.DASH_INTERCEPT, 18.0, "dash unavailable", false),
	]
	var decision := AIDecision.new(selected, candidates)
	var prediction := AITrajectoryPrediction.new(
		PackedVector2Array([
			Vector2(12.0, 60.0),
			Vector2(18.0, 52.0),
			Vector2(23.0, 46.0),
			Vector2(28.0, 40.0),
			Vector2(33.0, 36.0),
		]),
		PackedFloat32Array([0.0, 0.1, 0.2, 0.3, 0.4]),
		AITrajectoryPrediction.Status.COMPLETE,
		"max_horizon",
		1.0 / 60.0
	)
	var estimate := AIOpponentEstimate.new(4, 0.25, 0.5, 0.25, 0.25, 0.5, 0.25, 0.1, 0.0, 0.75)
	var payload := AIDashboardTelemetry._build_snapshot(
		observation,
		observation,
		decision,
		prediction,
		estimate,
		AIConfiguration.new(),
		"active",
		true,
		35,
		"test-session",
		7,
		123456
	)
	var packet := JSON.stringify(payload).to_utf8_buffer()
	if not _expect(
		packet.size() <= AIDashboardTelemetry.MAX_DATAGRAM_BYTES,
		"Dashboard snapshot exceeds the bounded UDP datagram size: %d bytes." % packet.size()
	):
		return
	if not _expect(
		payload["v"] == AIDashboardTelemetry.SCHEMA_VERSION
		and payload["policy"]["selected"]["intent"] == "intercept"
		and payload["policy"]["next_available"] == false
		and payload["policy"]["latency_usec"] == 35
		and payload["prediction"]["kind"] == "estimate"
		and payload["prediction"]["samples"].size() <= 4
		and payload["rival"]["n"] == 4
		and payload["policy"]["model"] == "not_applicable"
		and payload["policy"]["candidates"].size() == 6,
		"Dashboard payload omitted or misrepresented decision estimates/status."
	):
		return
	if not _expect(
		AIDashboardTelemetry.HOST == "127.0.0.1"
		and not payload.has("key_bindings")
		and not payload.has("training_records")
		and not payload.has("personal_data"),
		"Dashboard telemetry must remain loopback-only and exclude unrelated/private data."
	):
		return
	var telemetry := AIDashboardTelemetry.new()
	if not _expect(telemetry.start(), "Could not configure the local UDP telemetry sender."):
		return
	var max_publish_usec := 0
	for _sample in range(10):
		var started_at_usec := Time.get_ticks_usec()
		if not telemetry.publish_snapshot(
			observation,
			observation,
			decision,
			prediction,
			estimate,
			AIConfiguration.new(),
			"active",
			true,
			35
		):
			_expect(false, "Could not send a bounded loopback snapshot when no receiver is required.")
			return
		max_publish_usec = maxi(
			max_publish_usec,
			Time.get_ticks_usec() - started_at_usec
		)
	telemetry.stop()

	var controller: AIController = arena.get_node("AIController")
	if not _expect(
		not controller.dashboard_telemetry_enabled
		and controller._dashboard_telemetry == null,
		"Dashboard telemetry must remain disabled and socket-free by default."
	):
		return
	main_scene.queue_free()
	await process_frame
	print(
		"AI dashboard payload schema, estimate labeling, bounds, and disabled default passed; ",
		"max of 10 local publish samples: ",
		max_publish_usec,
		" usec."
	)
	quit()
