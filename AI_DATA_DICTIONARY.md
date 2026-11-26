# Keepy Uppy AI Data Dictionary

## Status and conventions

This is a **proposed** observation contract for a future Player 2 opponent. It is not a current API or serialized schema.

- **Existing:** declared in current GDScript, an inherited Godot property/method, or an active scene resource.
- **Derived:** computed from existing values; no field currently stores it.
- **Proposed:** requires a future snapshot/API or policy-owned memory.
- Dynamic engine state should be sampled at a physics-tick boundary (project default: 60 Hz). Strategy may consume a fresh snapshot at a lower rate, initially proposed as 20 Hz. Those rates are recommendations, not measured performance.
- External messages should use stable IDs and primitive values, not Node references, Godot instance IDs, or serialized resources.

## Player controlled by the policy (P2)

The current node is `Arena/Player2`, an instance of `player_placeholder.tscn` with `input_prefix = "player_2"`. The source script is `PlayerController`, extending `CharacterBody2D`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| Stable identity | **Proposed:** string, `"player_2"` | Map `Arena/Player2` / `PlayerActionCatalog.PLAYER_TWO_PREFIX`; the wire ID is not a current serialized field. | Yes, from scene role/prefix. | Fixed per match. |
| `global_position` | **Existing:** `Vector2` | Inherited `Node2D` property on `Arena/Player2`. | No. | Each physics tick. |
| `velocity` | **Existing:** `Vector2` | Inherited `CharacterBody2D` property on `Arena/Player2`. | No. | Each physics tick. |
| `facing_direction` | **Existing:** `Vector2` | `PlayerController.facing_direction`. | No. | Each physics tick. |
| `movement_state` | **Existing:** `PlayerController.MovementState` (integer-backed enum: `NORMAL`, `DASH`, `CLIMB`). | `PlayerController.movement_state`. | No. | Each physics tick. |
| `is_on_floor()` | **Existing:** `bool` return value | Call inherited `CharacterBody2D.is_on_floor()` after physics movement. It is a method, not a stored property. | Engine query. | Each physics tick. |
| `is_dashing` | **Existing:** `bool` | `PlayerController.is_dashing`. | No. | Each physics tick. |
| `dash_direction` | **Existing:** `Vector2` | `PlayerController.dash_direction`. | No. | Each physics tick. |
| `dash_available` | **Existing:** `bool` | `PlayerController.dash_available`. | No. | Each physics tick. |
| `dash_timer`, `dash_cooldown_timer`, `dash_refill_cooldown_timer` | **Existing:** `float` each | Same-named `PlayerController` fields. | No. | Each physics tick. |
| `coyote_timer`, `jump_buffer_timer`, `var_jump_timer` | **Existing:** `float` each | Same-named `PlayerController` fields. | No. | Each physics tick. |
| `jump_input_blocked_until_release` | **Existing:** `bool` | `PlayerController.jump_input_blocked_until_release`. | No. | Each physics tick. |
| `climb_stamina` | **Existing:** `float` | `PlayerController.climb_stamina`; maximum comes from `PlayerMovementConstants.CLIMB_MAX_STAMINA`. | No. | Each physics tick. |
| `arena_speed_multiplier` | **Existing:** `float` | `PlayerController.arena_speed_multiplier`, set by `LevelManager` from the selected arena. | No. | On arena change; include in snapshots if normalization needs it. |
| `is_grounded` | **Derived:** `bool` | Alias for the current `is_on_floor()` query, with the controller's platform-drop state considered if modeling jump availability. | Yes. | Each physics tick. |
| `jump_available` | **Derived:** `bool` | Estimate from grounded/coyote state, input gating, and jump-buffer/block state. No `jump_available` property exists. | Yes. | Each decision. |
| `direction` / speed features | **Derived:** `Vector2` / `float` | Normalize `velocity`; compare with facing and action direction. | Yes. | Each decision. |

Other useful current movement context is defined in `src/models/player/player_movement_constants.gd`: `MAX_RUN`, `GRAVITY`, jump/dash/climb constants, and related timing values. They are configuration constants, not per-frame observations.

## Rival (P1)

The rival is `Arena/Player1`, also a `PlayerController`. It has the same source properties and types as P2; observe the same fields rather than maintaining a second divergent schema.

| Observation | Status / type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| Stable identity | **Proposed:** string, `"player_1"` | Map `Arena/Player1` / `PlayerActionCatalog.PLAYER_ONE_PREFIX`. | Yes, from scene role/prefix. | Fixed per match. |
| Position, velocity, facing, movement state, floor state | **Existing:** `Vector2`, `Vector2`, `Vector2`, enum, `bool` | `global_position`, `velocity`, `facing_direction`, `movement_state`, and `is_on_floor()` on the P1 `PlayerController`. | Floor state is an engine query; others are direct. | Each physics tick. |
| Dash/climb/jump state | **Existing:** `bool`, `Vector2`, `float` timers, `float` stamina | Same fields as the P2 table on the P1 controller. | No. | Each physics tick. |
| Distance/relative state to P2 or balloon | **Derived:** `float` / `Vector2` | Subtract world positions and calculate vector length. | Yes. | Each decision. |
| Recent behavior or tendency | **Proposed:** bounded policy-owned history | Record prior actions/positions in the future AI match session. No opponent history or learning memory exists now. | Yes / new memory. | Event- or decision-driven. |

## Balloon

The node is `Arena/Balloon`, whose `BalloonController` extends `RigidBody2D`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| `global_position` | **Existing:** `Vector2` | Inherited `Node2D` property on the balloon. | No. | Each physics tick. |
| `linear_velocity` | **Existing:** `Vector2` | Inherited `RigidBody2D` property. | No. | Each physics tick. |
| `angular_velocity` | **Existing:** `float` | Inherited `RigidBody2D` property. | No. | Each physics tick if rotation is useful. |
| `gravity_scale`, `sleeping` | **Existing:** `float`, `bool` | Inherited `RigidBody2D` properties. | No. | Each physics tick. |
| `waiting_for_first_touch`, `player_contacts_armed` | **Existing:** `bool` each | `BalloonController` fields. | No. | Each physics tick / serve transition. |
| `ground_contact_reported`, `spike_contact_reported` | **Existing:** `bool` each | `BalloonController` fields. | No. | Event-driven or each snapshot. |
| `gravity_strength`, `air_resistance`, `horizontal_damping` | **Existing:** `float` each | `BalloonController` exported physics parameters. | No. | Static per selected arena/round unless modified. |
| `max_horizontal_speed`, `max_hit_speed`, `max_fall_speed` | **Existing:** `float` each | `BalloonController` exported clamps. | No. | Static per selected arena/round unless modified. |
| Relative position / distance to either player | **Derived:** `Vector2` / `float` | Balloon position minus player position. | Yes. | Each decision. |
| Direction / height | **Derived:** `Vector2` / `float` | Normalize velocity and compare Y with selected `ArenaData.playable_bounds`. | Yes. | Each decision. |
| Trajectory / intercept / time to ground | **Derived:** proposed `Vector2` path, `float` time estimate | Simulate or approximate from position, linear velocity, gravity, damping, collisions, and arena geometry. The game has no general trajectory predictor. | Yes. | Recompute at decision cadence or after contact/arena events. |
| Chance of an eligible player contact | **Derived / unverified:** probability or boolean estimate | Combine geometry with turn, arming, cooldown, and setup state. Distance alone is not legality. | Yes; exact answer needs a future engine query. | Each decision. |
| Last valid player to touch | **Existing:** nullable `CharacterBody2D` reference | `MatchManager.last_valid_toucher`; convert to stable `"player_1"` / `"player_2"` ID for serialization. | Map reference to ID. | On valid-contact signal / each snapshot. |

`BalloonController.pending_contact_impulses`, `player_contact_cooldowns`, and `setup_overlap_player_ids` are implementation dictionaries, not stable public observation fields. Do not serialize or let policy code mutate them. If exact contact eligibility is needed, add a narrow read-only query in the future.

## Match and turn

The source is `Arena/MatchManager`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| `match_state` | **Existing:** `MatchManager.MatchState` (`SETTING_UP`, `ACTIVE`, `ROUND_OVER`, `COMPLETE`) | `MatchManager.match_state`. | No. | Each physics tick and on transitions. |
| `accepting_gameplay_input` | **Existing:** `bool` | `MatchManager.accepting_gameplay_input`. | No. | Each physics tick. |
| `expected_balloon_player` | **Existing:** nullable `CharacterBody2D` | `MatchManager.expected_balloon_player`; map to stable player ID. This is the authoritative turn. | Map reference to ID. | On `balloon_turn_changed` and each snapshot. |
| `round_server`, `next_server`, `last_valid_toucher`, `priority_player` | **Existing:** nullable `CharacterBody2D` each | Same-named `MatchManager` fields; map to IDs. `priority_player` is push priority, not the balloon turn. | Map reference to ID. | On match/round/turn events. |
| `player_1_score`, `player_2_score` | **Existing:** `int` each | `MatchManager` score fields / `score_changed` signal. | No. | On `score_changed`. |
| `player_1_sets`, `player_2_sets` | **Existing:** `int` each | `MatchManager` set fields / `set_score_changed` signal. | No. | On `set_score_changed`. |
| `round_number` | **Existing:** `int` | `MatchManager.round_number` / `round_started`. | No. | On round transition. |
| `round_has_valid_contact` | **Existing:** `bool` | `MatchManager.round_has_valid_contact`. | No. | Each snapshot / contact event. |
| `round_end_reason`, `coin_toss_result` | **Existing:** `String` each | `MatchManager` fields. | No. | Event-driven. |
| `target_score`, `sets_to_win`, `round_intermission` | **Existing:** `int`, `int`, `float` | `MatchManager` exported match configuration. Defaults are 5, 3, and 1.5 seconds. | No. | Static match configuration. |
| `may_act` | **Derived:** `bool` | At minimum require `match_state == ACTIVE` and `accepting_gameplay_input`; it is not a current combined field. | Yes. | Each decision. |
| `may_touch_balloon` / legal action mask | **Proposed:** boolean or typed mask | Should be computed by an authoritative, read-only helper if required. Current checks are split between balloon arming/setup/cooldown and match turn validation. | Requires future query. | Each decision. |

Relevant signals include `coin_toss_completed`, `round_started`, `balloon_turn_changed`, `score_changed`, `set_score_changed`, `round_ended`, `set_won`, `set_ended`, `downward_fault_replayed`, and `match_ended`. There is no `set_started` signal.

## Arena and collision context

The active resource is `ArenaData`, accessible through `LevelManager.get_selected_arena()`.

| Observation | Status / exact type | Source and retrieval | Calculated? | Suggested cadence |
|---|---|---|---|---|
| `id` | **Existing:** `String` | `ArenaData.id`. | No. | On arena selection. |
| `playable_bounds` | **Existing:** `Rect2` | `ArenaData.playable_bounds`. | No. | On arena selection. |
| `safe_margin` | **Existing:** `Vector2` | `ArenaData.safe_margin`. | No. | On arena selection. |
| `player_1_spawn`, `player_2_spawn` | **Existing:** `Vector2` each | Same-named `ArenaData` properties. | No. | On arena selection/round reset. |
| `player_speed_multiplier`, `balloon_gravity_scale_multiplier`, `balloon_speed_multiplier` | **Existing:** `float` each | `ArenaData` fields; `LevelManager` applies them to shared controllers. | No. | On arena selection. |
| Surface roles | **Existing:** Godot groups on active map nodes | `scoring_ground`, `one_way_platform`, `trampoline`, and `climbable_wall`; inspect active scene metadata only through a future snapshot adapter. | May need a compact derived map representation. | On arena selection. |
| Normalized position / boundary distance | **Derived:** `Vector2` / `float` | Use `playable_bounds` and world positions. | Yes. | Each decision. |

## Snapshot schema recommendation

**Proposed:** use a versioned structure with `schema_version`, `match_id`, `sequence`, `physics_tick`, `controlled_player_id`, `opponent`, `balloon`, `match`, `arena`, and `derived`. Put current source fields under the appropriate owner and computed features under `derived`. For TCP, encode the structure as JSON with numeric vectors/rectangles and stable player strings; never include `ObjectID`, resource paths as model inputs, or mutable references.

Before any implementation, validate every field against its script declaration and confirm numeric scales on both arenas. Do not present predicted trajectory, action legality, opponent tendencies, or learned memory as current project data.
