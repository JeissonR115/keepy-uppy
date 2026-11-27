# Design

## Context

See `proposal.md` for motivation and the capability delta specs for externally observable behavior. The current `PlayerInputReader` reads global Input Map actions; `PlayerController` owns the physics step and `move_and_slide()`. `BalloonController` owns balloon physics and physical contacts, while `MatchManager` owns turn validation, faults, scoring, sets, and match state. The menu currently starts local two-player play only. There is no AI runtime, trajectory predictor, training harness, model runtime, or telemetry service.

The eight AI design documents are proposals, not active APIs. Their key integration seam is before `PlayerController` consumes input. The implementation must preserve existing input edge semantics and use the live match and physics owners as authorities.

## Goals / Non-Goals

**Goals:**

- Add a deterministic offline opponent first and keep local two-player as the default.
- Separate typed command intent, immutable observations, policy decisions, learned inference, and dashboard telemetry.
- Deliver incrementally with regression evidence before enabling dependent phases.
- Treat trajectory, legality estimates, opponent tendencies, and next actions as estimates; never let policy predictions replace game authority.
- Keep training and monitoring local, optional, bounded, and disableable.

**Non-Goals:**

- Changing movement physics, turn order, fault handling, point/set resolution, or the default two-player experience.
- Replacing the existing player controller or simulating keyboard events through the global Input Map.
- Requiring Python, a model, sockets, a dashboard, or Internet access to launch or play local two-player.
- Committing to ONNX, a native extension, or a particular learned model before compatibility and held-out performance are demonstrated.
- Retaining player identity or personal data across matches.

## Decisions

### 1. Add a P2-only input-source seam; retain the shared controller

Introduce a typed command provider at `PlayerInputReader` or its immediate boundary, preserving the methods and semantics consumed by `PlayerController`. Keep the current remappable keyboard provider as the default for both players. Select the AI provider only for P2 in the explicit human-versus-AI mode. Represent continuous horizontal/vertical intent separately from held jump/grab state and one-shot jump/dash edges. Clear edges on the following tick and on round/match resets; after reset, respect the controller's jump-until-release gate.

Do not set `velocity`, `global_position`, `movement_state`, dash internals, or `InputMap` from policy code. The existing controller continues to own jump buffers, collisions, climb, dash, and physics. A neutral command releases intent but lets normal controller deceleration resolve momentum.

**Alternative rejected:** inject simulated global key events. It would couple AI to remapping, allow two sources to collide, and make one-shot action ownership unclear.

### 2. Snapshot existing owners; add only narrow authoritative queries if required

Build a versioned immutable observation at the physics boundary from the two player controllers, balloon, `MatchManager`, and selected `ArenaData`. Use stable player IDs and primitive values, not Node references, object IDs, or mutable implementation dictionaries. Distinguish source values from derived values and policy memory.

The current contact-eligibility checks are split between balloon contact arming/setup/cooldowns and match turn validation. First consume authoritative turn/state values and treat geometric reach as an estimate. If the policy or training harness needs exact action eligibility, add and test a narrow read-only query on the existing owners; do not copy private contact dictionaries or let the policy resolve contacts.

Sample live state on the physics boundary. Begin with a bounded deterministic policy cadence (the documents propose 20 strategic decisions/second against the current default 60 Hz physics rate), profile it, and hold only continuous intent between decisions. One-shot edges are never held or replayed. Keep all in-process calculations bounded and synchronous work small; any future model/transport work must be asynchronous and must not block `_physics_process()`.

### 3. Use a deterministic utility baseline before learning

For each fresh observation, build a small candidate set covering receive/intercept, return/attack, recover, wait, and eligible movement-resource use. Apply hard match/input/turn constraints before utility ranking. Score remaining candidates using time and distance to an estimated contact, safe play-space, current movement state/resources, risk, and the configured style. Resolve ties deterministically. Return one strategic intent and one physical command, with the candidate scores and concise reason available for diagnostics.

Difficulty changes decision horizon, uncertainty tolerance, or ranking precision; style changes utility weights. Neither changes player/balloon physics. Easy-mode mistakes, if used, must be bounded policy choices and may not bypass hard legality constraints. The four named difficulty levels and styles are configuration values over this same policy path, not separate movement implementations.

### 4. Make trajectory prediction an explicitly approximate shadow estimate

Use the current balloon position/velocity and active gravity, air resistance, horizontal damping, velocity clamps, arena bounds, and relevant surface roles to project short fixed time steps. Recompute from authoritative state after each decision and contact; never feed predicted state back into the real balloon. Where collision timing or surface interaction cannot be represented faithfully, mark the estimate uncertain and shorten its useful horizon rather than asserting an exact landing/contact.

Keep trajectory logic out of `BalloonController`; its physics remains the source of truth. Derive parameters from active resources/controllers rather than hard-coded values from one arena. Compare predictions with observed trajectories in tests before using them to rank contact actions.

**Alternative rejected:** changing balloon physics or creating a second gameplay simulation. The former favors the AI; the latter risks drift and duplicates collision authority.

### 5. Keep adaptation bounded to one match

Maintain compact counts/aggregates for recent opponent movement, positioning, jump, dash, and reaction patterns. Update them only from observed gameplay, bound their history/size, expose tendencies as estimates, and reset rally intent at round boundaries. Initialize match memory at new-match start, retain bounded statistics across points/sets, and clear them at match end. Do not write player-specific histories to disk.

### 6. Gate ML on reproducible data and measured value

After the utility policy is playable and stable, add a separate offline episode harness with explicit seed ownership, known reset states, authoritative termination, and versioned observation/action/outcome records. Keep training packages out of the game's default runtime. Start by measuring supervised intercept/outcome prediction; evaluate RL only if the utility baseline has a demonstrated limitation and the harness, resets, reward, and legality requirements are satisfied.

Partition evaluation by whole matches or seeds, compare with the heuristic baseline, and report win/point outcomes, fault categories, valid return rate, invalid/stale actions, and decision time. Promote no model unless held-out results improve without rule-safety regressions. Label heuristic and learned decisions separately. Select an inference format only after Godot 4.7 and clean offline Windows/Linux compatibility are verified. No model/runtime is a startup dependency; a selected but unusable model produces a visible recoverable error, not a fabricated success or stale action.

**Alternative rejected:** adopting ONNX or shipping an external inference worker as the initial policy. Neither is present or verified in the project, and the deterministic GDScript policy provides a complete offline baseline without a new runtime dependency.

The first episode-generation step is a deterministic scripted reference opponent, not model training. Its defensive, aggressive, and balanced profiles reuse the utility evaluator; its variable profile selects among those priorities from an episode-seeded RNG at round boundaries. The harness can assign the reference policy to either player and record both sides so a match can be replayed and analyzed. It must classify incomplete or invalid runs separately and export only validated authoritative match completions. No profile is described as learned.

#### Current evaluation and inference gates (2026-11-26)

Tasks 8.1–8.3 do not declare a formal task-dependency graph. By their acceptance conditions, 8.1 can survey runtimes without a trained artifact, but selecting a model format/runtime requires a justified inference use case and a concrete candidate to verify operator support and packaging against. The 7.4 assessment found no measured limitation in the utility baseline, so 8.1 remains pending and blocked for lack of technical justification; do not install or select a runtime. Task 8.2 additionally requires an actual trained artifact and held-out improvement, neither of which exists. Task 8.3 is conditional on an optional model/runtime path being selected and attempted. Dashboard tasks 9.1–9.3 are independent of inference in this design, but monitoring alone does not demonstrate or improve heuristic strategy.

The current offline CLI can generate a seeded profile against one configured opponent profile and one arena per invocation. Records preserve profile, side, arena, decisions, and the final authoritative match winner/sets, but do not retain a per-round result/fault-event series or produce aggregate confidence estimates. Existing evidence (8 complete test episodes and a 4-episode reduced-format CLI smoke batch) validates the harness only; it is not a competitive profile comparison and is not held out. No measured strategic weakness currently justifies changing utility weights or adding an exact contact-eligibility API.

The approved non-ML evaluation is implemented as the reference-profile benchmark. A reduced-format smoke run verifies its matrix and authoritative event capture, but full development and held-out comparisons remain outstanding. Use those results to decide whether a focused heuristic adjustment or an authoritative legality query is justified; do not infer either from smoke data.

### 6.1 Add a non-ML reference-profile benchmark before inference

The approved benchmark is implemented as task 7.6 before model-runtime work. Use the 4x4
ordered profile matrix across all registered arenas and paired seeds, with
development and held-out pools kept disjoint. The default complete-match
sample is 30 seed blocks per ordered pairing and arena, configurable up to the
frozen pool size. Self-play reports seat balance rather than profile strength.

Continue to use `AIReferenceEpisodeRunner` and validate each `AIEpisodeRecord`.
Do not widen episode schema v2. A separate benchmark summary listens to the
existing authoritative `MatchManager.round_ended`,
`downward_fault_replayed`, and `set_won` signals to capture point, fault,
penalty, and set history that the episode terminal record does not contain.
Incomplete episodes remain visible but are excluded from statistics.

Report Wilson intervals for win rates and paired-seed, mirrored-side
differences. Mark undersized or imbalanced comparisons inconclusive. Action
counts and fault/outcome correlations can suggest where to inspect a heuristic;
they do not independently prove a trajectory, positioning, jump, or dash cause.
Only a repeated held-out limitation can justify subsequent heuristic changes or
reopening ML/runtime selection. The complete protocol is
`AI_BENCHMARK_SPECIFICATION.md`.

### 7. Isolate browser telemetry from gameplay and inference

When explicitly enabled, publish only latest-value, versioned telemetry snapshots to a loopback-only UDP receiver. Use a small optional dashboard sidecar based on the Python standard library to receive snapshots and serve a static browser UI over HTTP bound to `127.0.0.1`; expose read-only GET endpoints for the page and latest snapshot, with no command endpoint. Keep the UDP datagram compact, sequence-tagged, and bounded; drop stale snapshots instead of queueing or retrying. The dashboard keeps its own finite display history and marks stale data when updates stop.

This two-hop layout fits a browser with best-effort UDP telemetry without coupling dashboard traffic to an AI action protocol. Start no process or socket unless telemetry is selected. If Python/dashboard startup fails, report that diagnostic to the developer while the AI match continues. If profiling shows that sending telemetry can block, isolate the send path behind a fixed-capacity latest-value handoff.

**Alternative rejected:** sharing an inference/action channel with the dashboard or exposing a listener on all interfaces. Either would expand the dashboard's ability to affect or expose gameplay.

### 8. Resolve the scoring documentation conflict without changing runtime rules

The current `MatchManager._finish_round()` awards an ordinary point to `last_valid_toucher`, awards the opponent of the opening server when there was no valid contact, and resolves a faulting player through the existing fault path. The current `round-scoring` spec instead describes the opponent of the last valid toucher receiving an ordinary ground point. Update that requirement as a documentation correction, retaining current runtime code and test outcomes. AI decisions must observe authoritative match results rather than encode either interpretation independently.

## Risks / Trade-offs

- **[Input edge replays or changed keyboard behavior]** → Preserve the controller-facing contract, keep keyboard input as the default provider, and test remapping, held/edge semantics, reset, and simultaneous player inputs before adding policy behavior.
- **[Trajectory estimate diverges from Godot collisions]** → Derive parameters from active owners, test against recorded physics outcomes on each arena, label uncertainty, and rebase from live state; never use estimates to award outcomes.
- **[AI causes accidental out-of-turn contact]** → Filter intentional contact plans using authoritative expected-turn/match-state data, test close-range and simultaneous-contact cases, and leave actual faults to `MatchManager`.
- **[Prediction or utility work harms frame time]** → Bound candidate/horizon counts, measure decision cadence, and keep model inference, process management, and dashboard serving outside the physics wait path.
- **[Training learns from biased or leaked episodes]** → Record seeds and schema versions, split by complete match/seed, use authoritative outcomes, and compare every candidate with the deterministic baseline.
- **[Optional local service fails or exposes more than intended]** → Bind both telemetry and browser hosting to loopback, accept only telemetry, expose no action endpoint, bound payload/history, and test close/crash behavior on Windows and Linux.
- **[Pre-existing test failures obscure regressions]** → Establish a current baseline before phase 1; stop at unexplained failures and distinguish them from failures introduced by a phase.

## Migration Plan

1. Record Godot version, current focused/full test results, and the local two-player behavior baseline. Resolve unexplained baseline failures before runtime work.
2. Add the P2 source seam and observation snapshot; validate that default keyboard play remains unchanged.
3. Add typed actions and the deterministic utility controller; validate movement, edge clearing, turn safety, contacts, and a complete offline AI match.
4. Add and validate trajectory estimates, then utility scoring, difficulty/style, and match-local memory as separately gated increments.
5. Add reproducible episode/data tools and evaluate learning offline. Do not require a learned model to use heuristic AI.
6. Only after compatibility/evaluation gates pass, enable optional local model inference and optional dashboard telemetry.
7. Run Windows/Linux offline packaging and regression acceptance for the features actually included. If an optional feature fails, disable/remove that feature without changing the local two-player or heuristic path.

No existing save data, control binding, or scoring migration is expected. The only existing spec text migration is the ground-scoring correction described above.
