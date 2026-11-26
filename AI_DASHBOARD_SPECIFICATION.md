# Keepy Uppy AI Dashboard Specification

## Status and goals

This is a **proposed** design for an independent, optional, read-only local dashboard. No AI telemetry publisher, dashboard, or dashboard transport exists in the current project.

The dashboard helps a developer inspect a future P2 policy; it is not required for gameplay, training, or inference. Closing, disconnecting, or crashing it must have no effect on the match.

## Proposed layout and information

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

## Proposed telemetry format and transport

- Use opt-in **UDP snapshots to `127.0.0.1` at 10 Hz** as a proposed starting point. The game sends telemetry; the dashboard never sends commands.
- Keep telemetry separate from the optional TCP inference request/response channel. The dashboard cannot control P2 or alter match state.
- Each datagram carries a schema version, session/match IDs, monotonically increasing sequence, local timestamp, AI status, compact observation subset, current/next action, strategic reason/score summary, prediction summary, model state, and timing/error metrics.
- Use stable player IDs and numeric vectors as in `AI_DATA_DICTIONARY.md`. Do not send Node references, object IDs, key bindings, personal data, or model training records.
- Keep datagrams compact (proposed maximum 1200 bytes to reduce IP fragmentation). Omit or truncate optional history/reason details first; the dashboard can render its own bounded local history from received snapshots.
- UDP is best-effort: no retry, acknowledgment, retransmission, blocking wait, or unbounded queue. Keep at most the latest snapshot ready to send. Dropped samples are acceptable.
- If profiling reveals the chosen Godot send API can block, isolate telemetry sending from the physics thread; do not add a queue without a fixed capacity and drop policy.
- Disable telemetry entirely unless the developer explicitly enables it. Do not start a listener in the default local two-player mode.

## Connection loss and privacy

- The game does not need to detect whether a dashboard is listening; it sends only the configured optional loopback datagrams and continues regardless.
- The dashboard marks data stale after a configurable timeout, shows the last sequence/time, and may reconnect by resuming receipt of newer snapshots.
- On dashboard close/crash, no acknowledgment is awaited, no retry loop starts, no persistent backlog accumulates, and the match continues.
- Bind/target loopback only. No Internet or cloud endpoint is used. Do not publish telemetry to non-local interfaces.
- The inference worker, if later implemented, has its own lifecycle and failure UI; dashboard closure must not stop or pause inference.

## Acceptance and non-interference checks

1. With telemetry disabled, no dashboard socket, process, thread, listener, or queue is created.
2. With telemetry enabled but no receiver, the game runs without waiting, reports no gameplay error, and has no growing memory/packet backlog.
3. Close or forcibly terminate the dashboard during a match; movement, collisions, turn validation, scoring, and match completion continue through their existing owners.
4. Compare a repeatable local test run with telemetry disabled and with a receiver attached; gameplay state transitions and authoritative results must be identical. Measure any timing overhead separately.
5. Packet loss, reordering, malformed dashboard packets (if receiver parses any), stale snapshots, and reconnect do not produce actions or modify match state.
6. Confirm every telemetry value is marked existing, derived, or proposed consistently with `AI_DATA_DICTIONARY.md`.
7. Verify loopback-only behavior and clean shutdown on both Windows and Linux.

See `AI_COMMUNICATION_PROTOCOL.md` for transport comparison and `AI_IMPLEMENTATION_ROADMAP.md` for prospective delivery phases.
