# Keepy Uppy AI Integration Architecture

## Status and scope

This document describes the implemented heuristic architecture and optional monitoring path. The typed input-source boundary, P2-only playable-AI mode gate, read-only `AIObservation` v2 capture, bounded trajectory predictor, deterministic utility evaluator, match-local `AIOpponentMemory`, and 20 Hz in-process `AIController` exist. The policy is a heuristic, not a trained model. A separate offline reference-episode runner uses the explicit `OFFLINE_EPISODE` match mode and can assign its scripted policies to either side for reproducible data-generation tests; this does not change the playable AI target or local two-player mode. The non-ML benchmark and explicitly enabled read-only UDP/browser dashboard are implemented. Training and optional model inference remain future work.

## Current foundation

- `project.godot` starts `src/scenes/main/main.tscn` and autoloads only `AudioManager`.
- `Main` owns `Arena`, `PlayerCountMenu`, `ControlSettingsManager`, and `MainMatchPresentation`.
- `Arena` owns `Player1`, `Player2`, `Balloon`, `MatchManager`, `LevelManager`, and `Scoreboard`. Both player nodes share `PlayerController`; P2 is distinguished by `input_prefix = "player_2"`.
- `PlayerInputReader` delegates to a typed source. `PlayerKeyboardInputSource` reads global Input Map actions; `PlayerCommandInputSource` accepts typed intent. `PlayerController` owns the physics step, movement state, collisions, and `move_and_slide()`.
- `AIObservation.capture()` copies both players, balloon, `MatchManager`, and active `ArenaData` into schema v2 properties without retaining Nodes, Resources, arrays, or dictionaries.
- `AITrajectoryPredictor.predict()` uses a fresh observation plus a live physics-space query context to return a bounded path estimate. `AIController` calls it at a fixed 20 Hz decision cadence.
- `AIUtilityEvaluator` applies hard mode/input/turn/contact/prediction filters before scoring wait, recover, intercept, return, jump-intercept, and dash-intercept actions. `AIConfiguration` adjusts policy weights only.
- `AIOpponentMemory` retains at most 64 accepted observations from active human-versus-AI play and exposes movement, position, jump, dash, and balloon-response rates. Adaptive policy consumes these estimates after its minimum sample threshold; the estimates are not learned model output and are never persisted.
- `BalloonController` owns physical contacts and impulses. `MatchManager` owns legal turn, serve, scoring, sets, and match state.

## Arena navigation geometry

`AINavigationMap.build()` extracts a fresh map from the selected `ArenaData.map_scene`; the resulting surface IDs include the arena ID, so geometry from one selection cannot be reused under another. Current registered maps use either a `StaticBody2D` rectangle floor or `TileMapLayer` collision polygons. Extraction uses only upward-facing polygon edges for support surfaces, keeps the tile-set one-way flag/layer role, and reads `climbable_wall` groups as vertical spans. The hazard arena inherits Sky Towers geometry and contributes grouped spike/fan hazard locations. Touching support edges form walk links; overlapping regions form conservative jump/drop candidates, while climb candidates also require an extracted connecting wall span. The controller-backed test executes representative generated transitions and every supported command through `PlayerController`. These geometric bounds and tests do not prove every candidate is safe in every runtime state, so blocked edges are invalidated and replanned. Dash and wall-jump commands are available but are not currently inferred as arena graph edges. A stationary first serve is handled without a predicted contact deadline. No authored navigation fallback is currently needed.

The extractor reports maps unavailable when it cannot find support edges and records unsupported collision shapes in `extraction_errors`. It currently understands rectangle static shapes and tile collision polygons; other static shape types need an explicit extractor before they can contribute support. Visual polygons are not treated as collision. Hazard locations are estimates and do not represent full swept hazard volumes. The graph currently exposes only touching, same-height walk links; proximity alone never creates a jump, wall-jump, climb, drop, or dash link. These abilities execute through `PlayerController`, and movement or contact results remain physics-owned. The geometry and controller tests cover all four registered maps, with the controller-action exercise using Classic Court.

## Implemented and optional component view

```text
Current local two-player path (default)
Player 1 keyboard ──> PlayerInputReader ──> PlayerController (P1) ──┐
                                                                    ├─> shared physics/collisions
Player 2 keyboard ──> PlayerInputReader ──> PlayerController (P2) ──┘
                                                                       │
                                      BalloonController <───────────────┤
                                      MatchManager <── contacts/signals┘
                                            │
                                      Scoreboard/HUD

Explicit human-vs-AI path (opt-in through the main menu)
Player 1 keyboard ──> human input source ───────────────────> PlayerController (P1)
                                                                 ▲
Player 2 source selector ──> command source ───────────────────┘
                                      ▲
                                      │ intent only
                  AIController (20 Hz; GDScript heuristic)
                                      ▲
                                      │ typed observation snapshot
AIObservation.capture ── reads ── P1, P2, Balloon, MatchManager, ArenaData
       │
       ├──> AITrajectoryPredictor (bounded estimate; uncertain contacts labeled)
       ├──> AIOpponentMemory (bounded estimates from current-match P1 observations)
       ├── optional local Python/TCP inference adapter (not required)
       └── optional read-only UDP telemetry ──> independent dashboard
```

The local keyboard path, typed command source, snapshot builder, trajectory predictor, utility policy, scene-level AI match path, and optional dashboard telemetry exist today. The training/model transport remains proposed.

## Control and state flow

1. **Mode selection:** `MatchManager.MatchMode` defaults to local two-player. The main menu explicitly offers human-versus-AI; `OFFLINE_EPISODE` is reserved for the headless reference harness and is not exposed as a gameplay menu mode.
2. **Input ownership:** `PlayerController.set_ai_input_source()` accepts a non-keyboard source only for P2 in human-versus-AI mode. P1 remains on its current remappable keyboard source; local mode restores P2's keyboard source. Do not simulate key events or modify `InputMap`/`user://controls.cfg`.
3. **Observation:** `AIObservation.capture()` builds schema v2 from stable player IDs and primitive/value properties, not Node references. Capture at a physics-tick boundary. Read match/turn state from `MatchManager`, physical state from the player and balloon controllers, and bounds from the selected `ArenaData`.
4. **Prediction:** `AITrajectoryPredictor` projects the captured balloon state with active gravity, drag, velocity clamps, arena bounds, and a bounded query against the active physics space. It labels uncertain contacts, estimates the configured trampoline rebound, and never modifies live balloon or match state.
5. **Decision:** `AIUtilityEvaluator` scores receive/intercept, return/attack, recover, wait, and eligible jump/dash candidates. The playable AI requires active HVA gameplay and P2 turn ownership; the reference harness evaluates the configured P1/P2 side in offline-episode mode. Both require armed contacts and a usable prediction, except for a stationary estimate on the controlled side's own serve.
6. **Command:** provide horizontal/vertical axes and held/press/release action lists through `PlayerCommandInputSource`; the controller-facing `PlayerInputReader` methods remain unchanged.
7. **Execution:** the existing `PlayerController` remains responsible for jump buffering, dash/climb rules, velocity, collisions, surface behavior, and `move_and_slide()`. The AI must not set velocity, position, movement state, or dash internals.
8. **Authority:** `BalloonController` continues to detect contacts and calculate impulses. `MatchManager` continues to validate the expected toucher and update turns, faults, points, sets, and winner. The AI observes these results through state/signals; it never edits match fields.
9. **Reset:** clear per-rally command edges and tactical intent at `round_started` and on `balloon_turn_changed`; clear memory at `coin_toss_completed` (new match), retain bounded observations across rounds/sets, and clear on deactivation or `match_ended`. A turn-change reset drops stale command/route state only; it does not change match, balloon, or player physics state. Nothing is persisted.

## Input-source boundary

`PlayerInputReader` delegates to a `PlayerInputSource`. `PlayerKeyboardInputSource` preserves the current remappable Input Map behavior; `PlayerCommandInputSource` accepts typed commands for either stable player ID. `PlayerController.set_ai_input_source()` still checks both the P2 identity and `MatchManager.MatchMode.HUMAN_VS_AI`; the reference harness attaches its provider explicitly in `OFFLINE_EPISODE` mode.

`PlayerInputCommand` carries:

| Field | Meaning |
|---|---|
| `horizontal`, `vertical` | Continuous intent; the command source clamps both to `[-1, 1]`. |
| `held_actions` | Held action suffixes such as `jump` and `grab`. |
| `just_pressed_actions` | One-shot press edges, consumed by the command source. |
| `just_released_actions` | One-shot release edges, consumed by the command source. |

`PlayerController.reset_for_round()` clears active source state and pending command edges. `AIController` holds continuous intent between 20 Hz decisions and prevents repeated jump/dash edges while the same action remains selected. When `MatchManager.balloon_turn_changed` fires, the enabled AI clears its current command, previous intent, route progress, and last decision snapshot so incompatible contact intent cannot survive the transition; the next scheduled decision reads the new `expected_balloon_player`. Commands cannot override the controller's gameplay-input gate or the match authority.

## Observation and decision cadence

- **Current:** the project does not override `physics/common/physics_ticks_per_second`; current tests expect Godot's default 60 ticks/second.
- **Implemented predictor:** default horizon is 0.75 seconds, sampled at the active physics tick with a hard maximum of 120 steps. It rejects a snapshot from an earlier physics tick.
- **Implemented controller:** evaluates at 20 decisions/second and holds continuous intent between decisions. Decision cost has not been profiled.
- **Proposed:** attach match/session and sequence identifiers to external requests. Accept only the newest response for the active session. Reject malformed, out-of-range, or stale commands. Do not block `_physics_process()` on policy, socket, process, or dashboard operations.
- **Unverified target:** 100 ms maximum action age is a design limit to validate, not an observed latency figure. Any performance budget must be measured on target Windows and Linux builds.

## Match-rule safety

`MatchManager.expected_balloon_player` is the authoritative turn. `priority_player` only governs player-to-player push strength. `accepting_gameplay_input` and `match_state` gate play. `BalloonController` also applies contact-arming, setup-overlap, and cooldown checks. There is no current public legality-query API.

No exact contact-eligibility query was added: the policy uses authoritative match/turn and balloon contact-arming state as hard filters, while geometric reach remains an estimate. On P1's turn, the AI route-searches reachable support positions near future balloon samples, adding route travel time and estimated distance to the sample as costs. Rival proximity and bounded opponent-position tendencies may add costs only; they do not override route feasibility or create contact intent. On P2's own serve, the stationary balloon estimate permits the first contact. Distance or a predicted path is never proof of contact legality. Existing engine checks still resolve every physical contact and fault.

The focused identity/turn regression checks are `test_ai_observation.gd`, `test_ai_utility_evaluator.gd`, and `test_ai_turn_transition.gd`; they verify stable turn mapping, contact eligibility in both turn states, and stale-command clearing after an accepted contact.

## Trajectory prediction

The implemented predictor uses observation schema v2 and applies current project gravity, the balloon's active gravity scale, air resistance, horizontal damping, velocity clamps, and the engine physics tick size. It uses `ArenaData.playable_bounds` and a read-only shape query against the active physics space to classify nearby roles. Generic collisions stop the useful path as `UNCERTAIN`; the configured trampoline rebound may continue as an explicitly uncertain estimate. Waiting-for-first-touch and sleeping balloons are reported as stationary. A stale snapshot is rejected as uncertain.

The default horizon is 0.75 seconds (45 samples at the current 60 Hz default), with a hard limit of 120 steps. The policy consumes the path to select an estimated interception position; it does not calculate authoritative contact or time-to-ground. Tests compare free-flight predictions with sampled engine trajectories across all four registered arenas and verify surface uncertainty, trampoline estimates, and re-prediction after live contact.

Keep trajectory logic out of `BalloonController`; its physics remains the source of truth. Never feed projected state back to the balloon or treat a collision estimate as authoritative contact, fault, or outcome.

## Offline runtime options

### Recommended initial runtime: in-process GDScript

Run the hand-authored utility policy in the game process. It has no IPC, service startup, dependency packaging, or Internet requirement, and can read a typed snapshot directly. Keep it as the complete fallback even if an external model is later evaluated.

### Optional research runtime: local Python over TCP

For experiments only, a future explicitly enabled local worker may exchange versioned newline-delimited JSON over a loopback TCP connection. The game must remain playable without Python installed; sockets/processes start only after choosing the AI mode. Use asynchronous I/O, bounded queues, and explicit failure UI. Never connect to a remote host.

### ONNX inference

The project has no ONNX runtime. A future ONNX model would require a compatible local GDExtension/plugin or a separate inference worker, plus Linux and Windows packaging and licensing checks. Do not commit to ONNX until those compatibility checks pass; do not make a model or runtime download a requirement.

### Dashboard telemetry

The independent dashboard is read-only and optional. When `AIController.dashboard_telemetry_enabled` is selected, the game sends a latest-value schema-v1 UDP snapshot to `127.0.0.1:8766` at 10 Hz, capped at 1200 bytes. The separately launched Python-standard-library sidecar binds loopback UDP and HTTP (`127.0.0.1:8767` by default) and exposes only the static page and `GET /api/latest`. The game does not wait for a receiver, retry, or queue old packets. Next intent, inference timing, and model status are labeled unavailable/not applicable when the heuristic does not provide them. See `AI_DASHBOARD_SPECIFICATION.md`.

## Failure behavior

For optional external inference, timeout, disconnection, process exit, schema mismatch, stale sequence, or invalid action must discard the response and report a visible recoverable error. Pause/disable that AI match without scoring a point, changing a turn, or replaying an old jump/dash edge. Allow restart/reconnect or return to the menu. Local two-player mode must still launch if the worker cannot be started.

For the optional dashboard, receiver loss does not feed back to gameplay: UDP snapshots are dropped and the match continues. On restart, the receiver accepts a new telemetry session; the dashboard never controls the match.

## Platform and security boundary

GDScript in-process behavior is the portable baseline. The optional dashboard sidecar uses Python's standard library and binds to `127.0.0.1` only; it is manually launched and is not required by local two-player. Windows packaging and cross-platform performance remain unverified. Any future inference worker/runtime still requires separate compatibility and offline packaging checks.

No inference sockets, subprocesses, or ONNX components exist. The only implemented network path is the opt-in loopback dashboard telemetry sender and its independently launched read-only sidecar.
