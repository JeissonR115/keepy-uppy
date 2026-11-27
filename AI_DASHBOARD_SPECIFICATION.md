# Keepy Uppy AI Dashboard Specification

## Status and goals

The optional dashboard is implemented as an independent Python-standard-library sidecar and a static browser view. It monitors the in-process heuristic P2 policy; it is not required for gameplay, training, or inference. The game telemetry toggle defaults off. Closing, disconnecting, or crashing the dashboard has no gameplay command path and does not pause the match.

### Local launch

1. In Godot, open `src/scenes/levels/arena.tscn`, select `AIController`, and enable the exported `dashboard_telemetry_enabled` property. Leave it disabled for ordinary play. The game opens its UDP sender only after the AI controller activates in human-versus-AI mode.
2. From the project root, run `python3 tools/ai/dashboard_server.py` on Linux/macOS, or `py -3 tools/ai/dashboard_server.py` on Windows. The sidecar uses only Python's standard library.
3. Open `http://127.0.0.1:8767/`. Stop the sidecar with Ctrl+C. Deactivate the AI/match to close the game's sender; disabling the exported property also closes it on the next physics update.

The sender targets only `127.0.0.1:8766` at 10 Hz. The sidecar binds UDP port 8766 and HTTP port 8767 on loopback only. `--http-port` can change the browser port; the UDP port is intentionally fixed to match the game sender. No service is launched automatically. A missing receiver is expected and does not create retries, acknowledgements, or a packet backlog.

The browser polls the read-only `GET /api/latest` endpoint every 500 ms. The receiver retains one validated latest snapshot, rejects malformed, oversized, unsupported, or non-increasing same-session packets, and marks data stale after two seconds. Browser history is in-memory and limited to 50 received snapshots. The dashboard identifies the selected intent as a policy proposal, reports that the next intent is not exposed, labels trajectory and rival tendencies as estimates, and reports inference/transport latency as not applicable for the in-process heuristic.

The current UI intentionally does not claim support for facing direction, a distinct next action, intercept confidence, contact/fault event history, response timeouts, packet-loss counts, or an ML model. These values are not exposed by the current policy/telemetry path. The current policy's utility scores and compact reason codes are displayed, with reason codes expanded to human-readable explanations in the browser.

Telemetry uses compact schema v1 and is capped at 1200 bytes:

| Field | Contents |
|---|---|
| `v`, `sid`, `seq`, `at`, `status` | Schema version, local session ID, monotonic sequence, local send time in microseconds, and AI status. |
| `match` | State/mode, arena, physics tick, authoritative expected toucher, round, score, sets, and playable bounds. |
| `players.p1` / `players.p2` | Arrays ordered as position, velocity, movement state, grounded, dashing, and dash available. |
| `balloon` | Position/velocity and first-touch serve state. |
| `policy` | Heuristic/model status, difficulty/style, selected policy proposal/command, explicit unavailable next intent, candidate arrays `[intent, score, eligible, reason_code]`, source tick, and decision latency. Candidate reason codes are expanded to explanations by the browser. |
| `prediction` | Derived status/reason and up to two sampled `[time, position]` trajectory points. Coordinates are rounded for compact display. |
| `rival` | Availability, sample count, and rates ordered as movement left/idle/right; position left/center/right; jump; dash; balloon response. |

No player name, key binding, episode/training record, Node reference, or remote address is sent. The browser has no action or match-control endpoint.

## Dashboard layout

The implemented browser page has four sections matching the following layout. Items marked unavailable above remain future extensions rather than inferred or fabricated values.

Organize the independent dashboard into four views:

### Live arena

- Current status: disconnected, connected, AI idle, thinking, acting, paused/error.
- P1 and P2 positions, stable IDs, movement state, velocity, and facing.
- Balloon position and velocity; optional derived trajectory/intercept with the horizon and confidence clearly labeled.
- Current authoritative turn / expected toucher, match state, score, sets, round number, and selected arena.
- AI current action and next selected intent. Label the next intent as a policy proposal, not a guaranteed future action.

### Decision inspector

- Strategic intent: receive/intercept, return/attack, recover, or wait.
- Human-readable reason/features that influenced the choice.
- Candidate utility scores and rejected candidate reasons, if the policy exposes them.
- Model/policy identifier, version, status, and last successful decision.
- Predicted balloon intercept/outcome, explicitly marked as derived estimate rather than engine fact.

### History

- Timestamped decision/action timeline with observation sequence, match/round ID, action, strategic intent, and authoritative outcome when available.
- Recent snapshots for both players and the balloon, score/turn changes, and fault/contact events.
- Bounded rolling history; discard oldest entries rather than increasing memory without limit.

### Performance

- Decision time, inference time, transport round-trip time, and action age.
- Response timeout, rejected stale/invalid sequence count, packet loss/reconnect state.
- Update rate and last received sequence/timestamp.
- Keep unavailable metrics visibly unavailable; do not report fabricated zero latency or model state.

## Telemetry format and transport

- Use opt-in **UDP snapshots to `127.0.0.1:8766` at 10 Hz**. The game sends telemetry; the dashboard never sends commands.
- Keep telemetry separate from the optional TCP inference request/response channel. The dashboard cannot control P2 or alter match state.
- Each datagram carries the schema/session/sequence/time metadata, AI status, compact observation subset, selected policy proposal, strategic reason/score summary, prediction summary, heuristic/model status, and decision latency. A distinct future action is not currently exposed and is marked unavailable.
- Use stable player IDs and numeric vectors as in `AI_DATA_DICTIONARY.md`. Do not send Node references, object IDs, key bindings, personal data, or model training records.
- Keep datagrams at or below 1200 bytes to reduce IP fragmentation. The implementation uses bounded candidate/path summaries and rounded display values; an over-limit packet is rejected with a developer warning.
- UDP is best-effort: no retry, acknowledgment, retransmission, blocking wait, or unbounded queue. Keep at most the latest snapshot ready to send. Dropped samples are acceptable.
- If profiling reveals the chosen Godot send API can block, isolate telemetry sending from the physics thread; do not add a queue without a fixed capacity and drop policy.
- Disable telemetry entirely unless the developer explicitly enables it. Do not start a listener in the default local two-player mode.

## Connection loss and privacy

- The game does not need to detect whether a dashboard is listening; it sends only the configured optional loopback datagrams and continues regardless.
- The dashboard marks data stale after two seconds, shows the last sequence/time, and resumes receipt of newer snapshots after reconnect.
- On dashboard close/crash, no acknowledgment is awaited, no retry loop starts, no persistent backlog accumulates, and the match continues.
- Bind/target loopback only. No Internet or cloud endpoint is used. Do not publish telemetry to non-local interfaces.
- The inference worker, if later implemented, has its own lifecycle and failure UI; dashboard closure must not stop or pause inference.

## Acceptance and non-interference checks

1. With telemetry disabled, the game creates no telemetry socket, process, thread, listener, or queue. The sidecar is independent and only starts when launched manually.
2. With telemetry enabled but no receiver, the game runs without waiting, reports no gameplay error, and has no growing memory/packet backlog.
3. Close or forcibly terminate the dashboard during a match; movement, collisions, turn validation, scoring, and match completion continue through their existing owners.
4. Compare a repeatable local test run with telemetry disabled and with a receiver attached; gameplay state transitions and authoritative results must be identical. Measure any timing overhead separately.
5. Packet loss, reordering, malformed dashboard packets (if receiver parses any), stale snapshots, and reconnect do not produce actions or modify match state.
6. Confirm every telemetry value is marked existing, derived, or proposed consistently with `AI_DATA_DICTIONARY.md`.
7. Verify loopback-only behavior and clean shutdown on both Windows and Linux.

See `AI_COMMUNICATION_PROTOCOL.md` for transport comparison and `AI_IMPLEMENTATION_ROADMAP.md` for prospective delivery phases.

## Validation status

On Linux with Godot 4.7.2 and Python 3.12, focused tests verify schema bounds, valid and malformed packets, same-session sequence ordering, stale-state reporting, loopback UDP receive, read-only HTTP routes, disabled-by-default game telemetry, and identical authoritative match results with telemetry disabled versus enabled while the sender is stopped/re-enabled. A live match also delivered schema-v1 packets to the sidecar, which returned `connected` from its HTTP endpoint. Ten local publish samples had a maximum observed duration of 164 µs on this host; this is a spot measurement, not a platform performance guarantee. Windows packaging and cross-platform timing are not yet verified.
