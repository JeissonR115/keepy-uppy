# Design

## Context

See [proposal.md](proposal.md) for motivation and scope. The project already exports arena collision geometry and movement constants, but `NavGraph` currently validates graph structure rather than physical feasibility. Existing graphs are bundled JSON files; Test CPU already has an overlay and decision dashboard. The normal menu currently owns a Python policy coordinator and the scoreboard exposes its connection button.

The actual downward-hit window is 1.5 seconds in the balloon controller. `MatchManager` replays the point, and on the same player's second consecutive downward-hit fault subtracts one from that player's score (not below zero) and gives the opponent the next serve. The `round-scoring` main spec is stale at two seconds; this change updates its documentation only.

## Goals / Non-Goals

**Goals:**

- Make interactive CPU control exclusively GDScript-driven and keep any required Python training interface explicitly headless and opt-in.
- Derive stable graph data from each arena's current collision geometry and validate graph transitions using the player's actual movement behavior.
- Make disconnected or physically unusable routes observable and catch regressions across all catalog arenas.

**Non-Goals:**

- Change player or balloon physics, scoring, turn order, local two-player controls, or the 1.5-second rule.
- Remove offline training code that remains useful to an explicitly launched headless workflow.
- Add dependencies or make hand-edited coordinates the source of navigation data.

## Decisions

### Remove Python policy ownership from playable scenes

Do not instantiate or start `PythonPolicyMatchCoordinator` from the menu or match lifecycle. Remove the scoreboard button and its reconnect/status handlers, and remove launcher configuration that exists only for those flows. Keep the CPU controller's GDScript brain as the sole interactive brain.

If headless simulation/bridge pieces are still needed by training or automated tests, keep them reachable only from the dedicated headless simulation entry point. Document their command and purpose as developer tooling; do not make playable scenes depend on them or create a child process. Prefer deleting dead live-match-only coordinator/configuration code over leaving a dormant feature flag.

Alternative considered: leave the coordinator in place but set `enabled=false`. Rejected because the coordinator, configuration examples, reconnect path, and UI would remain a second runtime path that can be accidentally re-enabled.

### Generate candidate nodes from support geometry

Use the existing arena geometry exporter as the common source for solid collision shapes, transformed tile polygons, one-way platforms, bounds, and the player's current movement constants. Identify walkable top-facing surface spans, then sample candidate standing positions at deterministic intervals derived from the player's collision footprint. Reject candidates whose complete player footprint lacks support, overlaps a solid collider, or exceeds playable bounds. Derive stable IDs by sorting accepted positions in a fixed order.

Do not infer nodes from sprite pixels or copy the current JSON coordinates into a generator. Arena spawns can seed reachability checks but are not manually authored navigation nodes. Preserve one-way platform direction separately from solid surfaces so a platform underside cannot be mistaken for a walkable top.

Alternative considered: put a fixed coordinate grid over each arena. Rejected because it creates points inside walls and empty space and cannot represent per-arena surfaces reliably.

### Probe every directed transition in isolated gameplay physics

Build candidate transitions only between generated standing nodes that are plausible neighbors. Validate each candidate with a disposable player in an isolated copy of the selected arena and the normal `PlayerController` action path. Probe walking, jump, dash, falling, and down-plus-jump platform drop-through; retain wall-jump as a distinct supported transition where the existing movement allows it. Accept an edge only when the probe starts in a valid state and lands on the requested target within tolerance and a bounded frame limit.

Validate directions independently: never mark an edge bidirectional just because the endpoints are connected in one direction. Store measured travel cost and an explicit action type. Use the same probe path for generation and graph validation so runtime graph loading cannot accept transitions that the generator would reject.

Alternative considered: estimate jump reachability from movement constants alone. Rejected because walls, collision shapes, one-way behavior, and collision response make estimates insufficient to prove an edge is executable.

### Version generated graph data and fail visibly on validation errors

Bump the graph schema for the explicit transition types and deterministic generated data. Provide a headless GDScript generation/validation entry point that processes every catalog arena and writes stable JSON. Normal loading validates schema, arena identity, node clearance, transition types, and feasibility; invalid data produces a visible diagnostic and retains the existing CPU fallback instead of installing a partial graph.

Compute directed reachability from each arena's valid spawn-nearest node and report isolated nodes and other unreachable components. Do not silently drop such nodes during validation: the generator and dashboard must make topology defects inspectable. Tests enforce that critical spawn-to-arena routes are connected and that every retained edge passes its physical probe.

### Extend the existing Test CPU dashboard for evidence

Reuse the current graph overlay and decision panel. Display the selected arena, total nodes and edges, edge counts by type, and isolated/unreachable node IDs. Render each edge type distinctly and visibly flag invalid or unreachable components. Selecting a different arena must refresh both graph and metrics from that arena only.

Visual review is required for all four catalog arenas because collision geometry can be valid data but still expose a misplaced support classification. Keep headless structural/physics tests as the repeatable gate; use the dashboard to inspect the geometry alignment and navigation layers, not as a substitute for tests.

### Predict balloon rebounds against arena surfaces

Extend the local GDScript interception predictor to use the active arena's transformed solid collision geometry in addition to playable boundaries. Advance the balloon's current state in fixed physics-sized steps, sweep its collision footprint against geometry, and apply the existing rebound response at each contact. Keep the prediction read-only and bounded; do not change the live balloon's collision or scoring behavior.

Alternative considered: keep the current bounds-only predictor. Rejected because it misses internal walls and platforms and can select an unreachable interception. Compare predicted traces with real collision outcomes in focused tests for walls, solid platforms, and arena-specific surfaces.

### Preserve rule behavior and source limits

The CPU continues to use the current turn state and existing match resolution as authoritative. Add focused tests proving it will not contact the balloon out of turn or choose a downward hit that causes the existing fault; retain the exact 1.5-second window and repeat-offender score deduction. Split generator/probe/diagnostic code into focused GDScript modules as needed and run the project's line-limit check.

## Risks / Trade-offs

- [Complex transformed or concave geometry can produce false support spans] → Use the exported transformed collision data, player-footprint clearance checks, and per-arena dashboard review.
- [Probing every candidate edge can make graph generation slow] → Bound each movement probe, cache geometry for the arena generation run, and keep generation off the gameplay physics loop.
- [One-way collision masks or margins differ across arenas] → Run down-plus-jump probes against each arena's real platform layers and test at least one successful and one blocked drop-through.
- [A schema bump can invalidate existing graph fixtures or headless clients] → Regenerate all bundled graphs together, update protocol documentation and tests, and reject incompatible data with an actionable diagnostic.
- [Keeping the headless bridge may be mistaken for enabled gameplay AI] → Remove all menu/match references to it and document its direct, explicit developer-only entry point.
- [Large new GDScript modules can exceed the project limit] → Keep generation, probing, and dashboard reporting separated and check the line limit before completion.

## Migration Plan

1. Remove the live Python coordinator, launcher settings, reconnect UI, and their playable-scene tests; retain only tooling required by explicit headless training.
2. Implement geometry-derived candidate nodes and real-physics movement probes, then version and regenerate graphs for all catalog arenas.
3. Add graph schema/reachability diagnostics, CPU route recovery, collision-aware balloon prediction, and focused behavior tests.
4. Update the dashboard and protocol/navigation documentation; inspect every arena visually and run the full existing test set plus the source-line-limit check.

Rollback by restoring the prior generated graph JSON and GDScript fallback behavior if generation exposes a blocking arena issue. Do not re-enable Python policy startup as a rollback path.
