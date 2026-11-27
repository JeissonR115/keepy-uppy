# Keepy Uppy AI Communication Protocol

## Status and current project

No external inference transport or runtime is present. The project has no Python inference worker, TCP/WebSocket action channel, ONNX runtime, GDExtension, or AI process launcher. An optional loopback-only UDP telemetry sender and read-only Python-standard-library dashboard sidecar are implemented; they are disabled by default and do not provide commands.

The code does contain `AudioManager` multiplayer-aware dispatch, while the existing audio network test verifies the local `OfflineMultiplayerPeer`. This is gameplay audio compatibility, not a Python/AI bridge, and must not be repurposed as one.

The default game must continue working fully offline, with local two-player control, without starting a process, opening a socket, loading a model, or contacting a service. Any external inference remains an explicitly selected optional mode.

## Transport comparison

| Option | Proposed role | Benefits | Costs / constraints |
|---|---|---|---|
| In-process GDScript | **Recommended initial runtime and complete offline fallback.** | No transport, service, network permission, startup race, or packaging dependency; straightforward use of a typed observation snapshot. | Keep decision cost bounded and avoid policy code inside the physics owner. |
| Python over loopback TCP | Optional research/local inference worker. | Easy to iterate on training and model tooling; TCP provides ordered byte delivery. | Requires worker lifecycle, stream framing, async I/O, schema validation, timeout/restart behavior, optional Python packaging, and Windows/Linux smoke tests. |
| ONNX via GDExtension/plugin | Possible self-contained local inference after a runtime is selected. | Model inference can remain local without Python at runtime. | No ONNX runtime exists in the project; compatible Godot 4.7 extension builds, model opset, CPU/GPU behavior, licenses, and both target platforms must be verified. |
| UDP | **Implemented optional dashboard telemetry only.** | Low overhead; lost visualization snapshots are acceptable. | Not reliable or ordered; unsuitable for action commands that need matching sequence IDs and explicit failure handling. |
| WebSocket | Possible optional dashboard/browser stream, not the initial command channel. | Browser-friendly, bidirectional, can run locally. | Adds handshake/framing/lifecycle complexity and bidirectional input surface; must keep dashboard read-only and isolated from game commands. |

Use the GDScript path as the current heuristic implementation. If external inference is later justified, use a separately enabled loopback TCP worker with request/response semantics. Keep dashboard transport separate and read-only.

## Proposed TCP protocol

### Connection and framing

- Bind/connect to `127.0.0.1` only. Never expose a listener on all interfaces or connect to a remote/cloud endpoint.
- Encode UTF-8 JSON, one complete JSON object per line, terminated by `\n`. TCP is a byte stream; parse only complete lines and handle partial/multiple reads.
- Use a proposed maximum frame size of 64 KiB. Reject empty, oversized, malformed, unsupported-version, non-finite numeric, or out-of-range messages.
- Start the worker only after the user selects the future AI mode. Use a bounded queue and a worker/thread boundary; socket operations, process startup, JSON parsing, and inference must not block `_physics_process()`.
- On connect/restart, establish a new `session_id` and protocol handshake before accepting action responses.

### Request example

The following is an illustrative **proposed** compact schema, not a current runtime message:

```json
{"type":"observe","protocol_version":1,"session_id":"local-session","match_id":"match-0042","sequence":381,"physics_tick":17400,"sent_at_ms":812340,"controlled_player_id":"player_2","observation":{"match":{"state":"ACTIVE","expected_player_id":"player_2"},"self":{"position":[180.0,92.0],"velocity":[-14.0,22.0],"movement_state":"NORMAL","dash_available":true},"opponent":{"position":[83.0,100.0]},"balloon":{"position":[154.0,57.0],"velocity":[45.0,-90.0]}}}
```

The observation shape should be versioned and aligned with `AI_DATA_DICTIONARY.md`. Use stable IDs and numeric vectors; never serialize Node references, Godot instance IDs, or mutable engine resources. Include only fields required by the policy.

### Response example

```json
{"type":"action","protocol_version":1,"session_id":"local-session","match_id":"match-0042","sequence":381,"action":{"horizontal":-0.4,"vertical":-1.0,"jump_held":true,"jump_pressed":false,"dash_pressed":true,"grab_held":false}}
```

`action` maps to the proposed physical command in `AI_ACTION_SPECIFICATION.md`. Validate `horizontal` and `vertical` in `[-1, 1]`; accept booleans only for held/edge fields. Strategic rationale, if included for diagnostics, must not be required for command acceptance. Invalid messages are rejected and reported; do not silently coerce them into plausible actions.

## Cadence, sequence, and action age

- Sample the authoritative game state at the physics boundary; the current project uses Godot's default 60 Hz physics rate.
- Start external decisions at a proposed 20 requests/second and hold only continuous axes between responses. This is a starting point to profile, not a measured latency claim.
- Each request increments a monotonic `sequence` within one `session_id`; `match_id` and `physics_tick` allow transition and age checks.
- Accept only a response matching the active session, current match, and newest outstanding sequence. Reject duplicates, old sequences, future sequences, and results from a prior session.
- A proposed maximum response age is 100 ms. Measure this on supported machines before adopting it as a product threshold.
- Jump/dash press edges are consumed once for their sequence. Never replay an edge when holding an older response or after reconnect.
- If no timely response is available, the external AI match should enter a visible paused/recoverable state. Do not silently substitute an old action, random command, human keyboard input, or scoring/turn modification.

## Disconnect and restart behavior

1. Detect EOF, socket error, worker exit, timeout, malformed data, and version mismatch outside the physics step.
2. Stop accepting actions immediately; invalidate the active session so queued or late responses cannot be applied.
3. Notify the user and pause/disable the AI match without awarding a point or altering a rule.
4. Permit explicit retry/restart or return to the menu. A restarted worker must complete a fresh handshake with a new session before it can command P2.
5. Reset pending one-shot edges and tactical intent at match/rally boundaries as specified in the action and training designs.
6. If startup or packaging fails, the local two-player mode must still open and play normally; do not make Python or ONNX a project startup prerequisite.

## Windows and Linux packaging checks

Before enabling an external runtime, test clean/offline installations for both platforms:

- The game starts in local two-player mode with the optional worker/runtime absent.
- Explicit AI-mode selection either starts a bundled/available worker or reports a clear recoverable error.
- The worker binds only to loopback; verify with platform socket inspection and ensure no Internet dependency or download.
- Validate executable path, architecture, Godot 4.7 compatibility, permissions, process shutdown, and restart after forced worker exit.
- Exercise partial frames, multiple frames in one read, malformed/oversized JSON, wrong version/session/match/sequence, stale response, timeout, and invalid action range.
- Measure decision latency and ensure physics continues without awaiting inference.
- For ONNX, verify extension binaries, model/operator compatibility, CPU behavior, licenses, and offline model loading per platform.
- Keep protocol fixtures and deterministic tests versioned; reject incompatible schema versions rather than guessing defaults.

## Dashboard separation

The dashboard never shares an action channel. The implemented sender publishes version-1 latest-value telemetry to `127.0.0.1:8766` at 10 Hz, capped at 1200 bytes. The separate sidecar binds UDP `127.0.0.1:8766` and HTTP `127.0.0.1:8767`; its browser interface only reads `/` and `GET /api/latest`. Malformed or out-of-order same-session snapshots are discarded, history is bounded, and stale data is labeled. Packet loss, dashboard closure, or receiver absence only drops visualization. See `AI_DASHBOARD_SPECIFICATION.md` for schema and launch steps.
