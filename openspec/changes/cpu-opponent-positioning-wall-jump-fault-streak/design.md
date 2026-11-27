# Design

## Context

See [proposal.md](proposal.md) for motivation and [the spec deltas](specs/) for behavior. The regular CPU uses `LocalBrain`; Test CPU mode uses `TestCPUBrain`. Both have a rival-turn decision path, but only Test CPU currently sets the contact-suppression flag there. The Test CPU's rival-turn handler only moves when the balloon is already inside its safety distance.

The current navigation node generator samples support surfaces and records one-way metadata. The graph accepts `WALL_JUMP`, and the movement probe can exercise that action, but generated nodes are not wall-contact states. `NavGraphBrain` currently treats every route destination as a floor landing.

`MatchManager` counts confirmed downward faults, but clears the count whenever a valid contact is applied. Since each replay needs another accepted contact before the next fault, this clears the first fault before the same player can commit the next one.

## Goals / Non-Goals

**Goals:**

- Share a turn-safe rival-positioning policy across the regular local CPU and Test CPU without allowing movement to push or contact the balloon out of turn.
- Represent wall contact as a distinct, physically reachable navigation state and support routes into and out of that state.
- Keep the repeat-offender score rule reachable across its required replay while preserving the existing fault window and score arithmetic.

**Non-Goals:**

- Change player or balloon movement physics, turn order, normal contact impulses, two-player local controls, or the 1.5-second warning duration.
- Rework the headless bridge protocol beyond keeping its graph reader compatible with generated graph data.
- Add hand-authored navigation positions or external dependencies.

## Decisions

### Select a safe staging position for the rival turn

When the CPU is not the expected toucher, keep contact suppression active in the shared CPU action path. Use the existing balloon trajectory prediction and, when a graph is available, consider only nodes reachable from the CPU's current navigation state. Score candidate staging nodes by their proximity to the predicted future interception region and their route cost, rejecting candidates whose distance to the predicted balloon trace falls inside the existing contact safety envelope. Keep the current immediate evasion behavior as a fallback if no staging target passes those checks. Retain any existing opponent-obstruction behavior only when it also satisfies the same balloon separation constraint.

Use the existing contact radius, player collision footprint, and safety buffer to define the envelope rather than adding a new tunable. In graphless local play, choose a bounded safe staging point from the same predicted trajectory and arena bounds. This makes the behavior useful in both CPU modes without requiring the normal match brain to load a navigation graph.

Alternative considered: move toward the current balloon position whenever it is outside the contact radius. Rejected because it ignores trajectory, may push the balloon as it moves, and can cross into the contact area between decisions.

### Derive wall-contact nodes from collision geometry

Extend deterministic geometry sampling to identify vertical wall faces from collision normals. Sample candidate player-center positions along those faces using the player's collision footprint, wall-side orientation, arena bounds, and the same clearance query used for support nodes. Mark each accepted node as a wall-contact state; do not treat it as a standing support node.

Bump the navigation graph schema for the explicit node state and wall orientation. Generate the bundled graph data from each arena as before; do not hand-edit wall coordinates. Keep existing one-way support metadata and directed edge actions intact.

Alternative considered: attach a `WALL_JUMP` edge to the nearest floor node without a wall state. Rejected because route execution would not know which wall to contact or when the player has reached a valid launch state.

### Probe wall approach and wall-jump transitions independently

Extend the isolated movement probe to confirm wall contact at a wall node and to accept the correct terminal condition for each node kind: supported floor landing for support nodes, wall contact for wall nodes. Probe both approach edges and directed `WALL_JUMP` edges with the existing `PlayerController`; retain an edge only when the requested contact/landing state and destination tolerance are reached.

Update route arrival checks to require floor contact for support nodes and matching wall contact for wall nodes. From a wall node, issue the existing jump intent away from the contacted wall. The overlay should distinguish wall nodes and their wall-jump edges so geometry and route failures remain inspectable.

Alternative considered: infer wall-jump feasibility from movement constants or geometry alone. Rejected because wall reach, adjacent clearance, and landing behavior depend on actual collision and movement state.

### Preserve fault streak across replay contacts

Treat the streak as a sequence of confirmed downward-fault events, not as uninterrupted balloon contacts. Keep the offender and count when a valid contact is accepted during the point replay; update the streak only when a downward fault is confirmed. On a second confirmed fault by the same player, retain the existing one-point deduction clamped at zero and assign the opponent as next server. Reset the streak when a normal point completes, another fault type resolves, a different player commits the next downward fault, or a new match begins.

Leave warning start, expiration, and ground-contact resolution unchanged at 1.5 seconds. Add integration tests that pass through the accepted replay serve rather than calling the scoring helper twice in isolation.

Alternative considered: change the point result or shorten the fault sequence so the counter reaches two. Rejected because it changes scoring outcomes instead of repairing the stated repeat-fault rule.

## Risks / Trade-offs

- [Sparse or sloped wall geometry creates invalid anchors] → Require stable wall-facing normals, full player-shape clearance, deterministic sampling, and real movement probes.
- [A wall state can be selected as a destination when the player cannot reach it] → Require a validated incoming route and verify wall contact before advancing the route index.
- [A staging target becomes unsafe as the balloon trajectory changes] → Re-evaluate the predicted trace each decision and retain immediate evasion as the no-safe-route fallback.
- [The graph schema change invalidates bundled files or fixtures] → Bump the schema, regenerate all catalog graphs together, and test repository loading and diagnostics for every arena.
- [A fault streak persists too long after normal play] → Reset it at ordinary point completion, non-downward fault resolution, and new match initialization; test each reset path.

## Migration Plan

1. Implement turn gating and safe staging for both GDScript CPU brains, with focused contact and separation tests.
2. Add geometry-derived wall-contact node metadata, probe approach/jump transitions, update route state handling, and bump the graph schema.
3. Regenerate and validate all bundled arena graphs; verify wall nodes and routes in the Test CPU visualization.
4. Preserve same-player downward-fault state across replay setup and accepted serves; test first replay, second-fault deduction, zero-score clamping, opponent serve, and streak resets.
5. Run related CPU, graph, scoring, and local two-player tests plus the project source-line limit check.

Rollback by restoring the prior graph schema and generated bundles, the previous rival-turn policy, and the prior fault-counter lifecycle. Do not change physics or disable the penalty as a rollback.
