# Tasks

## 1. Baseline and rule-contract correction

- [x] 1.1 Run the project-open smoke check, focused movement/input/balloon/turn/scoring/menu tests, and the documented full `tests/test_*.gd` suite; record the exact Godot version and results, verify the existing two-player controls and scoring outcomes, and stop on unexplained baseline failures.
- [x] 1.2 Correct the `round-scoring` main spec from the verified `MatchManager` behavior without changing game code; verify the delta with `openspec validate implement-hybrid-ai-opponent --json` and confirm `test_round_scoring.gd` and `test_full_match.gd` still describe current scoring.

## 2. Phase 1 — P2 input source and observations

- [x] 2.1 Add a typed input-source boundary for P2 with the current remappable keyboard provider as default and AI selection only in explicit human-versus-AI mode; verify `test_input_map.gd`, `test_local_two_player_menu.gd`, and new source-ownership/reset tests.
- [x] 2.2 Build a versioned immutable observation from both players, balloon, match authority, and active arena; verify field values/types, state/turn mapping, stable IDs, and that no live Node references or mutable engine dictionaries escape.
- [x] 2.3 Add an authoritative read-only contact-eligibility query only if the AI requires it; verify its results against existing contact arming, setup-overlap, cooldown, turn, and fault tests, and document the observation/source contract in `AI_DATA_DICTIONARY.md` and `AI_INTEGRATION_ARCHITECTURE.md`.
- [x] 2.4 Gate phase completion on default local two-player regression and focused observation tests passing; document implemented fields separately from derived/proposed fields in the affected AI documents.

## 3. Phase 2 — Actions and shared movement

- [x] 3.1 Implement continuous axes, jump-held state, one-shot jump/dash edges, and grab-held intent through the shared player controller path; verify movement, jump, dash, climb, combined-action, and neutral-deceleration tests without direct physics writes.
- [x] 3.2 Clear action edges and command intent at round/match/source boundaries and honor jump-release gating after reset; verify no stale jump/dash replay across reset or source changes. Timeout behavior is deferred to asynchronous-provider integration; do not add timeout policy to the current in-process provider.
- [x] 3.3 Verify AI source ownership is P2-only and P1 remains independently remappable in local and human-versus-AI modes; update `AI_ACTION_SPECIFICATION.md` and the controls/mode documentation with the implemented behavior.

## 4. Phase 3 — Trajectory prediction

- [x] 4.1 Implement a bounded short-horizon predictor using the active balloon gravity, drag, velocity clamps, arena bounds, and relevant surface roles; verify projection behavior against sampled engine trajectories on each registered arena.
- [x] 4.2 Handle collision uncertainty, bounce/trampoline interactions, and re-prediction after contacts without changing live balloon state; verify uncertain cases are labeled and no estimate is treated as an authoritative contact or outcome.
- [x] 4.3 Document prediction inputs, limits, cadence, and estimate status in `AI_DATA_DICTIONARY.md` and `AI_INTEGRATION_ARCHITECTURE.md`; do not proceed to utility use until focused predictor tests pass.

## 5. Phase 4 — Utility strategy, difficulty, and style

- [x] 5.1 Implement deterministic candidate evaluation for receive/intercept, return/attack, recover, wait, and eligible jump/dash use, with hard match/input/turn constraints before scoring; verify candidate scores, reasons, eligibility filtering, and deterministic tie-breaking.
- [x] 5.2 Add easy, normal, hard, and expert difficulty plus defensive, balanced, aggressive, and adaptive styles using policy weights/horizons only; verify settings change decision priorities without modifying movement or balloon physics.
- [x] 5.3 Run scene-level tests for serves, valid contacts, out-of-turn danger, missed interception, and a complete offline human-versus-AI match; update the action and roadmap documents with the tested utility behavior and retain the GDScript fallback.

## 6. Phase 5 — Match-local opponent memory

- [x] 6.1 Add bounded observations of rival movement, positioning, jump, dash, and reaction patterns and expose them as estimates; verify repeated patterns can affect adaptive-style decisions without affecting authoritative rules.
- [x] 6.2 Reset rally intent per round, initialize match memory at new-match start, retain bounded statistics across points/sets, and clear them at match end; verify reset boundaries and absence of persisted personal data.
- [x] 6.3 Document memory limits, reset policy, and uncertainty in `AI_TRAINING_DESIGN.md` and the AI data dictionary; rerun adaptation and full-match tests before starting learning work.

## 7. Phase 6 — Offline training and evaluation

- [x] 7.1 Add an offline episode harness with explicit gameplay seed ownership, deterministic reset, authoritative terminal outcomes, and versioned records; verify identical seed/configuration runs begin identically and records contain no future-state leakage.
- [x] 7.2 Add bounded local export and schema validation for observations, commands, seeds, arena/configuration, and authoritative outcomes; verify unsupported versions and malformed/out-of-range records fail visibly.
- [x] 7.3 Implement and document a deterministic reference-opponent episode harness before training: support defensive, aggressive, balanced, and seeded-variable profiles on either player side; record both sides' observations/commands, profile, seed, initial state, duration, and authoritative terminal result; classify incomplete/discarded runs separately; verify reproducibility, profile diversity, legal turn behavior, and complete-record export. Do not train or claim a learned model in this task.
- [x] 7.4 Evaluate RL feasibility only after the baseline and episode prerequisites are stable; run an experiment only if a measured baseline limitation justifies it, and document reward, reset, legal-action, held-out results, and whether RL is retained or rejected. Assessment found no measured baseline limitation and identified missing authoritative legal-action masking and held-out evaluation; RL is rejected for the current phase without an experiment.
- [x] 7.5 Update `AI_TRAINING_DESIGN.md` and dependency/setup instructions with actual tools and results; verify regular game startup and local two-player play do not import training packages or require Internet access.
- [x] 7.6 Implement the approved non-ML reference-profile benchmark from `AI_BENCHMARK_SPECIFICATION.md`: balanced ordered profile matrix, mirrored sides, all registered arenas, disjoint development/held-out seeds, authoritative point/fault/set capture, bounded statistics, and inconclusive handling for undersized or invalid samples. Verified 64/64 reduced-format smoke matches across all four arenas and 16 ordered profile pairings; the report remained `smoke_only`.

## 8. Phase 7 — Verified local model inference

- [ ] 8.1 Select a model format/runtime only after verifying Godot 4.7 compatibility, licensing, operator support, and offline Windows/Linux packaging; record evidence before adding a runtime dependency. **Blocked:** no measured heuristic limitation or justified ML use case exists; runtime/operator selection is premature until a concrete model candidate and its required operators are identified.
- [ ] 8.2 Integrate a trained artifact locally only if held-out evaluation improves over the heuristic baseline without increasing invalid/stale actions; verify explicit model selection, accurate model status, clean load errors, and no remote access. If that integration uses an asynchronous provider, define and test timeout and stale-command handling there rather than in the in-process provider. **Blocked:** no trained artifact or held-out evaluation exists; requires a justified candidate and completion of 8.1.
- [ ] 8.3 Verify the heuristic policy and local two-player mode remain usable when the model/runtime is absent, disabled, incompatible, or fails to load; document model provenance, training command, version, and fallback behavior. **Blocked:** this integration-failure matrix depends on a selected and attempted optional model/runtime path in 8.1–8.2.

## 9. Phase 8 — Optional browser dashboard

- [x] 9.1 Implement the explicitly enabled loopback telemetry sender and read-only dashboard sidecar/browser view for match/player/balloon state, selected/next intent, reasons/scores, predictions, rival estimates, difficulty/style, latency, and model status; verify estimates and unavailable metrics are labeled accurately. Implemented the opt-in Godot UDP sender, Python-standard-library read-only sidecar, and browser view. The live end-to-end check received schema-v1 telemetry over loopback; unavailable next intent and heuristic-only model status are labeled accurately.
- [x] 9.2 Validate schema/version, bounded latest-value delivery/history, stale-data handling, loopback-only binding, and absence of browser action endpoints; verify malformed or oversized telemetry is rejected without gameplay effects. Python sidecar tests cover invalid/oversized/version-mismatched JSON, same-session ordering and new-session reconnect, stale marking, loopback binding, HTTP read-only routes, and latest-only storage. Godot verifies the 1200-byte sender bound.
- [x] 9.3 Test telemetry disabled, missing receiver, slow receiver, dashboard close/crash, and reconnect during play; verify match outcomes and timing behavior remain acceptable, then document launch, shutdown, privacy, and recovery in `AI_DASHBOARD_SPECIFICATION.md` and `AI_COMMUNICATION_PROTOCOL.md`. Identical authoritative matches passed with telemetry off and with the sender toggled off/on; a live sidecar received snapshots after reconnect. No-receiver and unpolled-browser runs remained gameplay-independent; the max of 10 local publish samples was 164 µs (not a cross-platform guarantee). Launch, shutdown, privacy, and limitations are documented.

## 10. Phase 9 — Integration and release acceptance

- [ ] 10.1 Run focused tests for input, movement, balloon prediction/contact, turn/fault rules, strategy, adaptation, training records, inference failure, and dashboard isolation; fix regressions before the full suite. Focused gameplay/AI/dashboard regressions passed. The inference-failure branch cannot be exercised while model/runtime tasks 8.1–8.3 remain blocked; this task remains pending.
- [ ] 10.2 Run the complete existing and new GDScript test suite plus offline episode/evaluation checks; verify local two-player and human-versus-AI matches preserve existing movement, turn, scoring, and set behavior. Offline checks passed, including a 64/64 reduced-format benchmark smoke. The full suite has one standalone failure in the untouched `test_control_settings_ui.gd`; 57 other GDScript tests passed. Keep pending until the unrelated failure is diagnosed or a green full-suite run is obtained.
- [ ] 10.3 Perform clean offline Windows and Linux checks for the default game and each enabled optional component; verify process/socket shutdown, no Internet traffic, and measured decision/telemetry cost before documenting supported platforms and performance. Linux smoke and telemetry timing were checked; Windows is unavailable in this environment, so cross-platform release acceptance remains pending.
- [x] 10.4 Reconcile all eight `AI_*.md` documents with implemented behavior, mark remaining optional/research items as such, and run `openspec validate implement-hybrid-ai-opponent --json` with no change-specific errors. Reconciled current behavior and limitations, corrected the telemetry timing value and dashboard-disabled wording, and validation passed with no change-specific issues.
