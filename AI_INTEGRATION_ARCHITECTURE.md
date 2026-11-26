# Keepy Uppy AI Integration Architecture

## Status and scope

This document describes a **proposed** future architecture. The current game has no AI input source, observation service, policy, model, or communication transport. The AI target is fixed as Player 2; Player 1 remains human. The existing local two-player match remains the default.

## Current foundation

- `project.godot` starts `src/scenes/main/main.tscn` and autoloads only `AudioManager`.
- `Main` owns `Arena`, `PlayerCountMenu`, `ControlSettingsManager`, and `MainMatchPresentation`.
- `Arena` owns `Player1`, `Player2`, `Balloon`, `MatchManager`, `LevelManager`, and `Scoreboard`. Both player nodes share `PlayerController`; P2 is distinguished by `input_prefix = "player_2"`.
- `PlayerInputReader` reads global Input Map actions directly. `PlayerController` owns the physics step, movement state, collisions, and `move_and_slide()`.
- `BalloonController` owns physical contacts and impulses. `MatchManager` owns legal turn, serve, scoring, sets, and match state.

## Proposed component view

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

Future explicit human-vs-AI path (proposed)
Player 1 keyboard ──> human input source ───────────────────> PlayerController (P1)
                                                                 ▲
Player 2 source selector ──> AI command source ────────────────┘
                                      ▲
                                      │ intent only
                         GDScript policy (default)
                                      ▲
                                      │ typed observation snapshot
Observation builder ── reads ── P1, P2, Balloon, MatchManager, ArenaData
       │
       ├── optional local Python/TCP inference adapter (not required)
       └── optional read-only UDP telemetry ──> independent dashboard
```

The solid current path exists today; the AI source, policy, snapshot builder, optional transport, and dashboard are proposed components only.

## Control and state flow

1. **Mode selection (future):** preserve the present menu choice and local two-player behavior. A separately selected human-versus-AI mode assigns the AI source exclusively to P2. No AI process starts in the default mode.
2. **Input ownership (future):** route exactly one command source to P2. Keep P1 on the current remappable keyboard source. Do not simulate key events or modify `InputMap`/`user://controls.cfg`.
3. **Observation:** at a physics-tick boundary, build a versioned immutable snapshot containing stable player IDs and values, not Node references. Read match/turn state from `MatchManager`, physical state from the player and balloon controllers, and bounds from the selected `ArenaData`.
4. **Decision:** evaluate the snapshot in the GDScript policy. The policy may select a strategy such as receive/intercept, return/attack, recover, or wait, but one arbitration step must output only one command for P2.
5. **Command:** send horizontal/vertical intent, jump held/press edge, dash press edge, and grab held through the proposed input-source seam at `PlayerInputReader` or its immediate boundary.
6. **Execution:** the existing `PlayerController` remains responsible for jump buffering, dash/climb rules, velocity, collisions, surface behavior, and `move_and_slide()`. The AI must not set velocity, position, movement state, or dash internals.
7. **Authority:** `BalloonController` continues to detect contacts and calculate impulses. `MatchManager` continues to validate the expected toucher and update turns, faults, points, sets, and winner. The AI observes these results through state/signals; it never edits match fields.
8. **Reset:** clear per-rally command edges and intercept plans at `round_started`; initialize match memory on the new-match `coin_toss_completed`; clear it at `match_ended`. Keep bounded opponent statistics only within the current match, including across sets.

## Input-source boundary

`PlayerInputReader` currently calls `Input.get_axis()` and `Input.is_action_*()` itself. A future implementation should separate that local keyboard adapter from a typed command provider while retaining the existing reader contract used by `PlayerController`.

The proposed command carries:

| Field | Meaning |
|---|---|
| `horizontal`, `vertical` | Continuous intent in `[-1, 1]`; maps to existing directional actions. |
| `jump_held` | Held state used by variable-height jump behavior. |
| `jump_pressed` | One-frame edge used by the jump buffer. |
| `dash_pressed` | One-frame edge; direction comes from the current axes/facing behavior. |
| `grab_held` | Held state used for climbing. |

This is a future contract, not an existing `PlayerCommand` class or method. A later implementation must ensure the local keyboard adapter retains current remapping and edge behavior. Commands are ignored or neutralized when gameplay input is not accepted; the controller and match remain authoritative.

## Observation and decision cadence

- **Current:** the project does not override `physics/common/physics_ticks_per_second`; current tests expect Godot's default 60 ticks/second.
- **Proposed:** sample engine-owned state at the physics boundary. A lightweight in-process policy can run at that rate. If the policy becomes expensive, begin at a proposed 20 decisions/second, then measure and adjust while holding only continuous intent between decisions; never repeat one-shot jump/dash edges.
- **Proposed:** attach match/session and sequence identifiers to external requests. Accept only the newest response for the active session. Reject malformed, out-of-range, or stale commands. Do not block `_physics_process()` on policy, socket, process, or dashboard operations.
- **Unverified target:** 100 ms maximum action age is a design limit to validate, not an observed latency figure. Any performance budget must be measured on target Windows and Linux builds.

## Match-rule safety

`MatchManager.expected_balloon_player` is the authoritative turn. `priority_player` only governs player-to-player push strength. `accepting_gameplay_input` and `match_state` gate play. `BalloonController` also applies contact-arming, setup-overlap, and cooldown checks. There is no current public legality-query API.

The future policy should avoid approaching/touching the balloon when P2 is not expected to touch, and may use a proposed engine-produced legal-action mask. Distance or an estimated trajectory must not be presented as proof of contact legality. Existing engine checks still resolve every physical contact and fault.

## Offline runtime options

### Recommended initial runtime: in-process GDScript

Run the hand-authored utility policy in the game process. It has no IPC, service startup, dependency packaging, or Internet requirement, and can read a typed snapshot directly. Keep it as the complete fallback even if an external model is later evaluated.

### Optional research runtime: local Python over TCP

For experiments only, a future explicitly enabled local worker may exchange versioned newline-delimited JSON over a loopback TCP connection. The game must remain playable without Python installed; sockets/processes start only after choosing the AI mode. Use asynchronous I/O, bounded queues, and explicit failure UI. Never connect to a remote host.

### ONNX inference

The project has no ONNX runtime. A future ONNX model would require a compatible local GDExtension/plugin or a separate inference worker, plus Linux and Windows packaging and licensing checks. Do not commit to ONNX until those compatibility checks pass; do not make a model or runtime download a requirement.

### Dashboard telemetry

The independent dashboard is read-only and optional. A proposed 10 Hz latest-value UDP snapshot to loopback is suitable because dropped visual telemetry is acceptable. Its queue must be bounded, and the game must not wait for a receiver. It must not share a command channel or be able to issue actions.

## Failure behavior

For optional external inference, timeout, disconnection, process exit, schema mismatch, stale sequence, or invalid action must discard the response and report a visible recoverable error. Pause/disable that AI match without scoring a point, changing a turn, or replaying an old jump/dash edge. Allow restart/reconnect or return to the menu. Local two-player mode must still launch if the worker cannot be started.

For the optional dashboard, connection loss is silent to gameplay: drop telemetry and continue the match. The dashboard can reconnect using the latest snapshot; it never controls the match.

## Platform and security boundary

GDScript in-process behavior is the portable baseline. Any Python worker, native ONNX runtime, or dashboard must be tested on Windows and Linux and packaged without Internet access. Bind to `127.0.0.1` only, validate protocol version and action ranges, and do not expose a listener in local two-player mode.

No sockets, subprocesses, ONNX components, or dashboard exist in the current project; these are proposals for later implementation only.
