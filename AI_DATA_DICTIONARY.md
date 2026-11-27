# Keepy Uppy AI Data Dictionary

## Status and conventions

This document covers the implemented in-process observation snapshot v2, bounded trajectory/opponent estimates, and proposed extensions. `AIObservation.capture()` copies live state into getter-only properties; it is not a general network protocol. Its explicit `to_dictionary()` form is used only by the versioned local episode-record schema. `AIController` consumes snapshots locally at a 20 Hz decision cadence.

- **Existing:** declared in current GDScript, an inherited Godot property/method, or an active scene resource.
- **Implemented:** copied into the current `AIObservation` v2 snapshot.
- **Derived:** computed from existing values; no field currently stores it.
- **Proposed:** requires a future snapshot/API or policy-owned memory.
- Dynamic engine state is sampled at a physics-tick boundary (project default: 60 Hz). The predictor requires the snapshot's physics tick to match the current tick. `AIController` requests a fresh snapshot at 20 Hz; the cadence is implemented but not profiled.
- External messages should use stable IDs and primitive values, not Node references, Godot instance IDs, or serialized resources.

## Implemented snapshot v2

The in-process type `AIObservation` exposes `schema_version`, `physics_tick`, and `controlled_player_id`, plus copied `player_1_*`, `player_2_*`, `balloon_*`, `match_*`, and `arena_*` values. It includes player movement/resources, balloon state and physics parameters, match state/turn/scoring values, and active arena metadata. Schema v2 adds the balloon collision radius/mask and trampoline rebound speed used by prediction. State enums and player references are mapped to stable strings. The public properties have no setters; the snapshot retains no Nodes, Resources, arrays, or dictionaries. The episode-record conversion uses primitive values/arrays and includes no match ID or external transport sequence.

The playable controller may additionally request `AIDownwardRiskSnapshot` from `MatchManager` for its controlled player. This getter-only value reports whether an authoritative downward warning is active and the player's prior downward-fault count. It is a narrow, read-only utility input rather than part of `AIObservation` or the episode-record schema. Predicted future contact points remain uncertain estimates and are never treated as guaranteed contacts or faults.

## Player controlled by the playable AI (P2)

The current node is `Arena/Player2`, an instance of `player_placeholder.tscn` with `input_prefix = "player_2"`. The source script is `PlayerController`, extending `CharacterBody2D`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| Stable identity | **Implemented:** string, `"player_2"` | `AIObservation.controlled_player_id`, derived from `PlayerActionCatalog.PLAYER_TWO_PREFIX`. | Yes, from fixed scene role/prefix. | Fixed per match. |
| `global_position` | **Existing:** `Vector2` | Inherited `Node2D` property on `Arena/Player2`. | No. | Each physics tick. |
| `velocity` | **Existing:** `Vector2` | Inherited `CharacterBody2D` property on `Arena/Player2`. | No. | Each physics tick. |
| `facing_direction` | **Existing:** `Vector2` | `PlayerController.facing_direction`. | No. | Each physics tick. |
| `movement_state` | **Existing / Implemented:** source is `PlayerController.MovementState`; snapshot uses stable strings `normal`, `dash`, `climb`. | `PlayerController.movement_state` -> `AIObservation.player_2_movement_state`. | Mapped enum. | Each capture. |
| `is_on_floor()` | **Existing / Implemented:** `bool` return value | Inherited `CharacterBody2D.is_on_floor()` -> `AIObservation.player_2_is_on_floor`. | Engine query. | Each capture. |
| `is_dashing` | **Existing / Implemented:** `bool` | `PlayerController.is_dashing` -> `AIObservation.player_2_is_dashing`. | No. | Each capture. |
| `dash_direction` | **Existing / Implemented:** `Vector2` | `PlayerController.dash_direction` -> `AIObservation.player_2_dash_direction`. | No. | Each capture. |
| `dash_available` | **Existing / Implemented:** `bool` | `PlayerController.dash_available` -> `AIObservation.player_2_dash_available`. | No. | Each capture. |
| `dash_cooldown_timer` | **Existing / Implemented:** `float` | `PlayerController.dash_cooldown_timer` -> `AIObservation.player_2_dash_cooldown_timer`. Other dash timers remain source-only in v1. | No. | Each capture. |
| `jump_input_blocked_until_release` | **Existing / Implemented:** `bool` | `PlayerController.jump_input_blocked_until_release` -> `AIObservation.player_2_jump_input_blocked_until_release`. | No. | Each capture. |
| `climb_stamina` | **Existing / Implemented:** `float` | `PlayerController.climb_stamina` -> `AIObservation.player_2_climb_stamina`; maximum comes from `PlayerMovementConstants.CLIMB_MAX_STAMINA`. | No. | Each capture. |
| `arena_speed_multiplier` | **Existing / Implemented:** `float` | `PlayerController.arena_speed_multiplier` -> `AIObservation.player_2_arena_speed_multiplier`. | No. | Each capture / arena change. |
| `is_grounded` | **Derived:** `bool` | Alias for the current `is_on_floor()` query, with the controller's platform-drop state considered if modeling jump availability. | Yes. | Each physics tick. |
| `jump_available` | **Derived:** `bool` | Estimate from grounded/coyote state, input gating, and jump-buffer/block state. No `jump_available` property exists. | Yes. | Each decision. |
| `direction` / speed features | **Derived:** `Vector2` / `float` | Normalize `velocity`; compare with facing and action direction. | Yes. | Each decision. |

Other useful current movement context is defined in `src/models/player/player_movement_constants.gd`: `MAX_RUN`, `GRAVITY`, jump/dash/climb constants, and related timing values. They are configuration constants, not per-frame observations.

## Rival (P1)

The rival is `Arena/Player1`, also a `PlayerController`. It has the same source properties and types as P2; observe the same fields rather than maintaining a second divergent schema.

| Observation | Status / type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| Stable identity | **Implemented by field role:** `player_1_*` properties | `AIObservation` uses P1-prefixed fields; no separate P1 ID property is emitted. | Yes, from fixed scene role/prefix. | Fixed per match. |
| Position, velocity, facing, movement state, floor state | **Existing:** `Vector2`, `Vector2`, `Vector2`, enum, `bool` | `global_position`, `velocity`, `facing_direction`, `movement_state`, and `is_on_floor()` on the P1 `PlayerController`. | Floor state is an engine query; others are direct. | Each physics tick. |
| Dash/climb/jump state | **Existing:** `bool`, `Vector2`, `float` timers, `float` stamina | Same fields as the P2 table on the P1 controller. | No. | Each physics tick. |
| Distance/relative state to P2 or balloon | **Derived:** `float` / `Vector2` | Subtract world positions and calculate vector length. | Yes. | Each decision. |
| Recent behavior or tendency | **Implemented estimate:** `AIOpponentEstimate` rates | `AIOpponentMemory.observe()` samples active HVA observations and estimates horizontal movement, arena position bucket, jump transitions, dash starts, and movement toward the balloon. | Yes, from a maximum of 64 recent observations; not trained or persisted. | Each AI decision (20 Hz). |

### Opponent-memory estimates

`AIOpponentMemory` accepts only new-physics-tick observations while the match is active in human-versus-AI mode. It retains a rolling window of at most 64 samples and exposes immutable `AIOpponentEstimate` rates for left/idle/right movement, left/center/right arena position, jump, dash, and movement toward the balloon. Jump and dash rates represent detected transitions; the other rates represent the fraction of samples in each category. These are coarse, timing-dependent observations, not claims about intent or a trained prediction.

The adaptive utility profile falls back to its balanced baseline until eight samples are available. The AI controller clears memory on activation, new-match `coin_toss_completed`, deactivation, and match end; observations are not written to disk or associated with personal identity. Per-round intent resets do not erase match-level statistics.

## Explicit offline episode records

`AIObservation.capture()` defaults to P2 for the playable AI and accepts either stable player ID for the offline reference harness. The observation schema remains v2 and contains no live nodes. `AIObservation.to_dictionary()` emits only schema-v2 primitive values, stable IDs, numeric arrays, and booleans; it does not serialize Nodes, Resources, object IDs, control bindings, or personal identifiers.

Episode record schema v2 stores match and opponent seeds, arena, configured and opposing profiles, selected player side, the initial observation, per-player decision observations, selected intents, active profile, exact submitted commands, duration in physics ticks, an explicit finish reason/status, and the authoritative terminal winner/sets. The reference harness records both player sides so the scripted match can be reproduced; the existing playable AI can still record its P2 decisions under the `utility_baseline` label. Each side is bounded to 512 decisions (1024 total). Validation requires complete, non-truncated records with valid observations, commands, profiles, and an authoritative result; incomplete and discarded runs are reported but are not exportable as complete matches.

JSONL export is limited to 16 files, 4 MiB per file, and 64 MiB total under `user://ai_episodes/`; full bounds reject further writes visibly and do not delete existing data. The offline CLI is `tools/ai/run_reference_episodes.gd`; it cycles profiles evenly when invoked with `--profile all`, validates each completed match before export, and reports incomplete/discarded runs and observed profile/action counts. These reference-policy records are heuristic evaluation data only; the runner does not declare them ready or useful for training. Recording and export are opt-in and do not run during ordinary local two-player or human-versus-AI play.

## Balloon

The node is `Arena/Balloon`, whose `BalloonController` extends `RigidBody2D`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| `global_position`, `linear_velocity` | **Existing / Implemented:** `Vector2` each | Inherited properties -> `AIObservation.balloon_position`, `balloon_velocity`. | No. | Each capture. |
| `angular_velocity` | **Existing / Implemented:** `float` | Inherited `RigidBody2D` property -> `AIObservation.balloon_angular_velocity`. | No. | Each capture. |
| `gravity_scale`, `sleeping` | **Existing / Implemented:** `float`, `bool` | Inherited properties -> `AIObservation.balloon_gravity_scale`, `balloon_sleeping`. | No. | Each capture. |
| `waiting_for_first_touch`, `player_contacts_armed` | **Existing / Implemented:** `bool` each | `BalloonController` fields -> corresponding `AIObservation.balloon_*` properties. | No. | Each capture / serve transition. |
| `ground_contact_reported`, `spike_contact_reported` | **Existing:** `bool` each | `BalloonController` fields. | No. | Event-driven or each snapshot. |
| `gravity_strength`, `air_resistance`, `horizontal_damping` | **Existing / Implemented:** `float` each | `BalloonController` parameters -> corresponding `AIObservation.balloon_*` properties. | No. | Each capture. |
| `max_horizontal_speed`, `max_hit_speed`, `max_fall_speed` | **Existing / Implemented:** `float` each | `BalloonController` clamps -> corresponding `AIObservation.balloon_*` properties. | No. | Each capture. |
| `collision_radius`, `collision_mask`, `trampoline_rebound_speed` | **Existing / Implemented in v2:** `float`, `int`, `float` | `BalloonController.balloon_collision_radius`, inherited `collision_mask`, and `trampoline_rebound_speed` copied to `AIObservation`. | No. | Each capture. |
| Relative position / distance to either player | **Derived:** `Vector2` / `float` | Balloon position minus player position. | Yes. | Each decision. |
| Direction / height | **Derived:** `Vector2` / `float` | Normalize velocity and compare Y with selected `ArenaData.playable_bounds`. | Yes. | Each decision. |
| Trajectory positions and sample times | **Implemented estimate:** `AITrajectoryPrediction` exposes copied `PackedVector2Array` positions and `PackedFloat32Array` sample times. | `AITrajectoryPredictor.predict()` uses this snapshot, current project gravity, active physics-space collision queries, and the live `BalloonController` only for its `World2D`/RID context. It retains no live nodes. | Yes. | Caller-controlled; recompute from a fresh physics-tick snapshot after contacts or arena changes. |
| Intercept / time to scoring ground | **Proposed:** `Vector2` / `float` | Not returned yet. Scoring-ground contact currently ends the useful estimate as uncertain rather than predicting an authoritative point. | Yes. | Future policy decision cadence. |
| Chance of an eligible player contact | **Derived / unverified:** probability or boolean estimate | Combine geometry with turn, arming, cooldown, and setup state. Distance alone is not legality. | Yes; exact answer needs a future engine query. | Each decision. |
| Last valid player to touch | **Existing:** nullable `CharacterBody2D` reference | `MatchManager.last_valid_toucher`; convert to stable `"player_1"` / `"player_2"` ID for serialization. | Map reference to ID. | On valid-contact signal / each snapshot. |

`BalloonController.pending_contact_impulses`, `player_contact_cooldowns`, and `setup_overlap_player_ids` are implementation dictionaries, not stable public observation fields. Do not serialize or let policy code mutate them. If exact contact eligibility is needed, add a narrow read-only query in the future.

## Match and turn

The source is `Arena/MatchManager`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| `match_state`, `match_mode` | **Existing / Implemented:** stable `String` values in snapshot | `MatchManager` enums map to `local_two_player`, `human_vs_ai`, or the harness-only `offline_episode` in `AIObservation`. | Enum mapping. | Each capture. |
| `accepting_gameplay_input` | **Existing / Implemented:** `bool` | `MatchManager.accepting_gameplay_input` -> `AIObservation.accepting_gameplay_input`. | No. | Each capture. |
| `expected_balloon_player` | **Existing / Implemented:** stable `String` ID | `MatchManager.expected_balloon_player` maps to `"player_1"`, `"player_2"`, or `"none"`; this is the sole authoritative contact-turn value. `AIController` compares it with `controlled_player_id` through the utility evaluator. | Reference mapped to stable ID. | Each capture. |
| `round_server`, `next_server`, `last_valid_toucher`, `priority_player` | **Existing / Implemented:** stable `String` IDs | Same-named `MatchManager` references map to `AIObservation` IDs. `priority_player` is push priority, not the balloon turn. | Reference mapped to stable ID. | Each capture. |
| Scores, sets, `round_number`, `round_has_valid_contact` | **Existing / Implemented:** `int` or `bool` | Corresponding `MatchManager` values copied to the same-named `AIObservation` properties. | No. | Each capture. |
| `round_end_reason`, `coin_toss_result` | **Existing:** `String` each | `MatchManager` fields. | No. | Event-driven. |
| `target_score`, `sets_to_win` | **Existing / Implemented:** `int` each | `MatchManager` settings copied to `AIObservation`; `round_intermission` is not in v2. | No. | Each capture. |
| `may_act` | **Derived:** `bool` | At minimum require `match_state == ACTIVE` and `accepting_gameplay_input`; it is not a current combined field. | Yes. | Each decision. |
| `may_touch_balloon` / legal action mask | **Proposed:** boolean or typed mask | Should be computed by an authoritative, read-only helper if required. Current checks are split between balloon arming/setup/cooldown and match turn validation. | Requires future query. | Each decision. |

Relevant signals include `coin_toss_completed`, `round_started`, `balloon_turn_changed`, `score_changed`, `set_score_changed`, `round_ended`, `set_won`, `set_ended`, `downward_fault_replayed`, and `match_ended`. When enabled, `AIController` responds to `balloon_turn_changed` by clearing stale submitted commands and transient intent; the following decision captures the new expected-player value. The signal does not transfer rule authority to the controller. There is no `set_started` signal.

## Arena and collision context

The active resource is `ArenaData`, accessible through `LevelManager.get_selected_arena()`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| `id`, `playable_bounds`, `safe_margin` | **Existing / Implemented:** `String`, `Rect2`, `Vector2` | `ArenaData` values copied to corresponding `AIObservation.arena_*` properties. | No. | Each capture. |
| `player_1_spawn`, `player_2_spawn` | **Existing / Implemented:** `Vector2` each | Same-named `ArenaData` values copied to `AIObservation`. | No. | Each capture / round reset. |
| `player_speed_multiplier`, `balloon_gravity_scale_multiplier`, `balloon_speed_multiplier` | **Existing / Implemented:** `float` each | `ArenaData` values copied to `AIObservation`. `LevelManager` applies the configured values to shared controllers. | No. | Each capture / arena selection. |
| Surface roles | **Existing and queried transiently:** Godot groups on active physics colliders | Predictor collision queries classify `scoring_ground`, `one_way_platform`, `trampoline`, players, and other colliders. No node/group reference is retained in `AIObservation` or the prediction result. Trampoline rebound is estimated; other collisions stop the usable path as uncertain. | Yes, from the active physics space. | During each bounded prediction. |
| Normalized position / boundary distance | **Derived:** `Vector2` / `float` | Use `playable_bounds` and world positions. | Yes. | Each decision. |

## Implemented trajectory estimate

- **Physics:** applies the active balloon gravity scale, project default gravity vector/strength, air resistance, horizontal damping, and axis velocity clamps at `1 / Engine.physics_ticks_per_second` per sample.
- **Bounds and contacts:** limits the projection to `ArenaData.playable_bounds` and queries the active physics space with the balloon's collision radius/mask. Scoring ground, one-way platforms, players, and unclassified colliders are reported as uncertainty and stop that projected path. A trampoline applies the game's configured vertical rebound minimum to the estimate and continues it as uncertain.
- **Bound:** default horizon is 0.75 seconds; at the project's default 60 physics ticks/second that is 45 steps. The hard limit is 120 steps. Requested horizons beyond the caller's step cap return `TRUNCATED`; a collision may shorten the estimate earlier.
- **Statuses:** `COMPLETE` means no modeled boundary/contact stopped the sampled path; `UNCERTAIN` identifies stale input, bounds exit, or a collision/rebound estimate; `TRUNCATED` means the step cap shortened the horizon; `STATIONARY` is returned while the balloon is waiting for its first touch or sleeping when the requested horizon fits the cap. `stop_reason` distinguishes these cases.
- **Limits:** no general collision solver, scoring outcome, contact legality, intercept point, or time-to-ground is produced. Generic rebounds and dynamic player movement remain uncertain. A prediction is never fed back to the real balloon or treated as a match event.
- **Cadence:** there is no automatic predictor loop. The caller must capture and predict on the same physics tick; stale snapshots return `UNCERTAIN`. The proposed 20 Hz strategic cadence remains unmeasured.

**Proposed external schema:** use a versioned structure with `schema_version`, `match_id`, `sequence`, `physics_tick`, `controlled_player_id`, `opponent`, `balloon`, `match`, `arena`, and `derived`. Put source fields under the appropriate owner and computed features under `derived`. For TCP, encode only numeric vectors/rectangles and stable player strings; never include `ObjectID`, resource paths as model inputs, or mutable references.

Opponent behavior rates are available only as coarse, bounded `AIOpponentEstimate` values described above. Do not present action legality, intercept points, time-to-ground, or learned memory as current project data.

## Implemented dashboard telemetry v1

The optional `AIDashboardTelemetry` sender publishes a compact schema-v1 UDP snapshot to loopback only when `AIController.dashboard_telemetry_enabled` is explicitly enabled and the human-versus-AI controller activates. It sends at 10 Hz and rejects a serialized datagram over 1200 bytes. This is a read-only monitoring schema, not the episode-record format or an action protocol.

Top-level `v`, `sid`, `seq`, `at`, and `status` mean schema version, local session ID, increasing sequence, local send time in microseconds, and AI status. `match` carries the authoritative state/mode, arena ID, physics tick, expected toucher, round, points, sets, and playable bounds. `players.p1` and `.p2` are arrays ordered as `[position, velocity, movement_state, is_on_floor, is_dashing, dash_available]`. `balloon` carries `p` (position), `v` (velocity), and `serve` (waiting for first touch).

`policy.selected` is the currently selected heuristic policy proposal, not a confirmed future engine action. Its `command` array is `[horizontal, vertical, jump_held, jump_pressed, dash_pressed]`. `policy.candidates` contains `[intent, utility_score, eligible, reason_code]`; the browser maps reason codes to explanations. `policy.next` is null with `next_available=false` because the current policy does not expose a distinct next intent. `model=not_applicable` and null decision latency are explicit when those values are unavailable. `prediction` is always marked as an estimate and contains at most two sampled points. `rival.rates` order is movement left/idle/right, position left/center/right, jump, dash, and movement toward the balloon. Display vectors are rounded to tenths and utility/rate values to hundredths to keep packets bounded; this precision is for visualization, not episode data.

The dashboard does not serialize personal data, controls, Node/resource references, or training records. Its browser history is local and bounded to 50 snapshots; the sidecar retains only the latest valid packet.
