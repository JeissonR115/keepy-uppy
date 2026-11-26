# Design

## Context

See `proposal.md` for motivation and scope. This design is based on the current workspace, not on the removed AI implementation or older design documents.

- `project.godot` targets Godot 4.7, starts `src/scenes/main/main.tscn`, and declares only `AudioManager` as an autoload. The installed editor used for this analysis reports Godot 4.7.2.
- `Main` contains `ControlSettingsManager`, `Arena`, `PlayerCountMenu`, and `MainMatchPresentation`. `Arena` instantiates `Player1` and `Player2` from the same `player_placeholder.tscn`; `Player2` changes `input_prefix` to `player_2` and uses its own visual profile. The arena sets `start_match_on_ready = false`; choosing an arena calls `MatchManager.restart_match()`.
- `PlayerController` owns the shared `CharacterBody2D` physics loop and `move_and_slide()`. `PlayerInputReader` currently reads the global Input Map directly. There is no input-source interface, AI node, observation API, AI runtime, socket client/server, Python launcher, ONNX runtime, model, or training harness in the current code/configuration.
- Each player has seven remappable keyboard actions: left, right, up, down, jump, dash, and grab. `ControlSettingsManager` applies bindings from `user://controls.cfg`; AI control must not synthesize keyboard events or rewrite those bindings.
- `MatchManager` is authoritative for match state, server, expected toucher, contacts, faults, score, sets, and winner. `BalloonController` computes contact impulses and only applies a queued impulse after match validation. The HUD consumes signals; an AI must not write score or turn state.
- `LevelManager` selects `ArenaData` and applies each arena's bounds, spawn positions, and player-speed multiplier. `ArenaData` also provides balloon gravity/speed multipliers. Player collision and arena roles include scoring ground, one-way platforms, trampolines, and climbable walls.
- Project tests are individual `SceneTree` GDScript scripts run with Godot `--headless --path . --script res://tests/<name>.gd`; `README.md` also documents a loop over `tests/test_*.gd`. The player module document contains a stale reference to the removed `test_cpu_controller.gd` and historical results that do not match the current test inventory; verify such claims against the actual files and current test runs.

## Goals / Non-Goals

**Goals:**

- Preserve one authoritative movement, collision, turn, contact, and scoring implementation for both players.
- Define a stable, serializable Player 2 identity and a strict observation/action boundary for a future opponent.
- Separate verifiable current fields from derived observations and proposed interfaces, and identify values that require a future engine-side query instead of duplicating private rules.
- Keep the initial runtime offline, optional, and independent of external model services.
- Make future Python inference and dashboard transport non-blocking and unable to change match rules.

**Non-Goals:**

- Implement an AI, alter game code or scenes, add dependencies, models, datasets, network listeners, or new menu behavior in this documentation change.
- Replace or modify local two-player mode, physics constants, player controls, scoring, turns, or arena resources.
- Claim an existing trajectory predictor, recent-opponent memory, legal-action API, test harness, or model interface.

## Decisions

### Player identity and mode

Document Player 2 as the fixed AI slot in a future human-versus-AI mode, with Player 1 human. Identify the slot by the arena's `Player2` role and `PlayerActionCatalog.PLAYER_TWO_PREFIX`, not by a transient `ObjectID` or display color. Keep local two-player as the default; entering an AI match must be an explicit future mode selection. This resolves the requested target without changing the present menu.

### Preserve the movement executor; replace only its input source

Introduce a future typed command/source seam at `PlayerInputReader` (or its immediate boundary), leaving `PlayerController` as the sole owner of movement and physics. The source contract needs horizontal and vertical axes, jump held plus jump-pressed edge, dash-pressed edge, and grab-held. These map to behavior the controller already reads; discrete actions must preserve the edge semantics used for jump buffering and dash start. Continuous axes may be held between AI decisions.

The local source continues to read the existing Input Map, including remapped bindings. An AI source supplies commands directly and never injects synthetic `InputEventKey` values. At match start, exactly one source owns Player 2; prevent simultaneous human and AI command sources. The AI emits intent only: it does not set `velocity`, transform, `movement_state`, collision state, or `MatchManager` fields.

Alternatives considered: driving `PlayerController` by setting velocity or moving nodes would bypass `move_and_slide()`, surface interactions, dash/climb rules, and collision callbacks; simulating keyboard events would couple the AI to user remapping and global input. Both are rejected.

### Snapshot observations from authoritative owners

Build a typed, immutable observation snapshot at a physics-tick boundary. Use stable IDs (`player_1`, `player_2`) and scalar/vector values rather than serializing node references. Organize the data dictionary into:

- **Existing player values:** `global_position` and `velocity` from `CharacterBody2D`; `facing_direction`, `movement_state`, `is_dashing`, `dash_direction`, `dash_available`, dash/coyote/jump timers, and `climb_stamina` from `PlayerController`; `is_on_floor()` and collision queries as engine methods.
- **Existing balloon values:** `global_position`, `linear_velocity`, `angular_velocity`, `gravity_scale`, `sleeping`, `waiting_for_first_touch`, `player_contacts_armed`, and contact state from `BalloonController`.
- **Existing match values:** `match_state`, `accepting_gameplay_input`, `round_number`, scores, sets, `round_server`, `expected_balloon_player`, `last_valid_toucher`, `priority_player`, and `round_has_valid_contact` from `MatchManager`.
- **Existing arena values:** `playable_bounds`, player spawns, and arena multipliers from the selected `ArenaData`.
- **Derived values, explicitly labeled:** relative positions and distances, normalized position/velocity, estimated intercept point/time, ground-risk estimate, and a candidate action mask. Balloon trajectory prediction and opponent behavior history do not currently exist.

Do not treat distance as proof that a contact is legal. The authoritative eligibility rules are distributed between `BalloonController` contact arming/setup-overlap/cooldown checks and `MatchManager` turn validation. Add a narrow read-only legality query or an engine-produced action mask in a later implementation if the policy needs an exact answer; until then, document geometric contact chance as an estimate and let existing engine rules decide every actual contact and fault.

Alternatives considered: let the AI inspect arbitrary scene nodes or private dictionaries directly; rejected because it couples policy code to scene layout and private implementation details. A versioned snapshot is easier to test and serialize for optional external inference.

### Hybrid policy, with hand-authored runtime first

Use an in-process GDScript policy for the first playable implementation. A strategic state layer can distinguish serve/receive, intercept, return/attack, recover, and wait; a utility evaluator ranks legal candidate intents using the same snapshot; one arbitration step emits one command per decision. Physics responses remain reactive through the shared controller. Read the expected toucher and `match_state`; never try to score directly or intentionally submit an invalid turn.

Treat machine learning as an optional later policy component, not a prerequisite for the game to run. Begin with deterministic hand-authored utility behavior and scripted baselines. If data justifies ML, train offline from versioned observations/actions and evaluate against those baselines before replacing any policy. A small supervised intercept/outcome predictor can be evaluated before reinforcement learning. RL should wait until there is a reproducible headless episode harness, seed control, reward validation, and stable action masks; none currently exists.

Candidate reward terms for a later training design: match/set win, valid in-turn contact, safe return quality, out-of-turn fault, missed serve, balloon ground fault, and resource use. Keep the primary reward tied to match outcomes; bound shaping rewards so repeated low-value contact or camping cannot outperform winning. Generate episodes locally and offline; do not make Internet access or a hosted model a runtime requirement.

### State reset and match authority

Reset per-rally trajectory estimates, pending command edges, and tactical targets on `round_started` and every new match. Reset opponent-adaptation memory on `coin_toss_completed` for a new match; retain only bounded match-local statistics across points/sets, and clear them on `match_ended`. The existing manager emits `round_started`, `set_won`/`set_ended`, and `match_ended`; do not invent a `set_started` signal. If the eventual policy needs a different reset boundary, document it as an intentional contract change before implementation.

The AI observes score and turn through `MatchManager`; only its existing signals and rules update them. `expected_balloon_player` is the authoritative turn; `priority_player` only governs player-to-player push strength and is not the turn. Keep a neutral/wait command when input is disallowed or the match is not `ACTIVE`.

### Decision timing

The project does not override `physics/common/physics_ticks_per_second`; its tests expect Godot's default 60 Hz. Sample engine state at physics boundaries. An in-process policy may decide every physics tick; for a costlier policy, start with 20 decisions/s and hold continuous intent between decisions while sending jump/dash edges once. Treat 20 Hz as a proposed starting rate, not a measured performance result.

No policy or transport may await a response inside `_physics_process()`. For external inference, accept only the newest response matching the current match and sequence number. If its result is stale, malformed, out of range, or unavailable, reject it rather than replaying an old edge. A proposed 100 ms action TTL is a fail-safe design target to validate, not an observed latency guarantee.

### Optional offline communication

Keep the GDScript path as the default and fully offline path. If external inference is later needed, use an explicitly enabled, loopback-only Python worker over TCP, not a remote service. Use UTF-8 newline-delimited JSON with protocol version, match/session ID, monotonically increasing tick/sequence, stable player ID, typed observation, and a response with the matching sequence and typed actions. Validate ranges and version before accepting a response.

Use a bounded asynchronous queue and a worker/thread boundary so socket reads, process startup, JSON parsing, and inference cannot stall physics. On disconnect or timeout, discard stale commands, report the failure, and pause/disable the AI match through an explicit recoverable UI flow; never award a point or alter a rule as fallback. Process restart must establish a new session and sequence before commands are accepted. Bind only to `127.0.0.1`; no Internet, cloud endpoint, or inbound network exposure is needed.

Alternative comparison:

- **In-process GDScript:** recommended for the initial runtime; no bridge, packaging, Internet, or IPC latency, and easiest reuse of the game state. Keep policy cost bounded and isolate it from `PlayerController`.
- **Python over TCP:** useful for research/training and a possible optional local inference process. It requires a framed/versioned protocol, process lifecycle, timeouts, packaging Python for Windows/Linux, and disconnect handling. It must not be required by the default game.
- **ONNX:** can make inference local and model packaging self-contained only after runtime support is chosen. The current project has no ONNX runtime or native extension. Godot 4.7 integration would require a compatible GDExtension/plugin or a separate local inference process; verify Linux and Windows builds and licenses before selecting it. Do not assume native ONNX support.
- **UDP/WebSocket:** not selected for request/response actions because delivery/order and reconnection handling are more complex than loopback TCP. Best-effort UDP is suitable for optional read-only dashboard telemetry.

The external worker should be independently testable and launched only when an AI match explicitly requests it. If the platform cannot start or package the worker, the project must still open and local two-player play must remain available.

### Optional independent dashboard

Make the dashboard read-only and opt-in. A future telemetry publisher can emit a latest-value snapshot at 10 Hz over loopback UDP; it must not accept action commands, wait for a receiver, or hold the match thread. Dropped packets are acceptable for visualization; each packet includes schema version, match ID, sequence, timestamp, AI mode/state, both player positions, balloon position/velocity, current/next action, strategic reason, prediction, utility scores, model status, and decision/transport timing. If there is no listener, no queue grows and gameplay is unchanged.

Keep action communication (TCP request/response) separate from dashboard telemetry (UDP snapshots) so closing or crashing the dashboard cannot stop or steer the AI. A Python dashboard can bind to loopback and work offline; telemetry should expose no player data outside the local machine.

### Documentation evidence and staleness

The eight requested documents must mark each statement as **Current**, **Derived**, **Proposed**, or **Unverified**. In particular, do not carry forward AI classes, bridge protocols, datasets, `match_seed` fields, or CPU menu modes from removed code or historical OpenSpec archives. The current player module still mentions a removed CPU test, and the match module says `_ready()` starts a match even though `arena.tscn` disables `start_match_on_ready` and the menu calls `restart_match()`; record and correct such discrepancies in the new audit rather than relying on prose.

## Risks / Trade-offs

- [Policy logic duplicates contact/turn rules and diverges] → Keep `MatchManager` and `BalloonController` authoritative; expose a tested read-only legality query only if needed.
- [External inference blocks physics or returns stale edges] → Use asynchronous I/O, sequence IDs, bounded queues, action TTL, and reject stale/invalid responses; pause the AI match on loss.
- [Python or native ONNX packaging differs across Linux and Windows] → Keep GDScript as a complete fallback and require per-platform packaging smoke tests before enabling external inference.
- [Self-play rewards exploit shaping terms rather than winning] → Keep match outcome as the primary objective; compare with baselines and inspect fault/reward distributions.
- [Existing docs or test status are stale] → Cite source paths and rerun targeted tests when generating the audit; never report prior pass/fail notes as current results without revalidation.
- [Telemetry affects gameplay or leaks beyond the local host] → Make it opt-in, read-only, loopback-only, bounded, and best-effort.

## Migration Plan

This change has no runtime migration or rollback: it only plans documentation. During the later apply phase, create the eight root Markdown files listed in `proposal.md`, cross-check names and types against source, and validate documentation links and OpenSpec artifacts. Do not restore or re-create the removed AI runtime, and do not modify game code, scenes, settings, dependencies, or assets.

## Open Questions

None block this documentation plan. Player 2 is the agreed fixed AI slot for the future human-versus-AI mode; runtime integration and model selection remain proposals, not implementation commitments.
