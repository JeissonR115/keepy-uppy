# Design

## Context

See `proposal.md` for motivation and `specs/ai-tactical-control/spec.md` for observable requirements. The existing AI makes decisions at 20 Hz from `AIObservation`, `AITrajectoryPredictor`, `AIUtilityEvaluator`, and match-local rival estimates. `AIAction` currently converts a small set of horizontal/jump/dash decisions to `PlayerInputCommand`; the real controller already owns jumping, climbing, one-way-platform descent, dash, collision, and movement state. `LevelManager` instantiates one of four registered map scenes, while `ArenaData` currently stores bounds/spawns/tuning but no navigation metadata. `MatchManager` owns expected turns, downward warnings, confirmed repeated downward faults, points, and rounds.

## Goals / Non-Goals

**Goals:**
- Add a low-cost route and tactical layer over current observations, prediction, utility scoring, and input commands.
- Derive arena topology automatically when the scene's collision representation supports reliable extraction, and make any authored fallback explicit and testable.
- Make route and intercept decisions explainable and recover safely when movement does not follow an estimate.
- Keep all movement, balloon contacts, fault resolution, and scoring under existing game owners.

**Non-Goals:**
- Replace the existing heuristic controller or create another input/physics implementation.
- Add ML/RL, persistent learning, an inference runtime, external service, or new gameplay abilities.
- Add a special “down touch,” manipulate contacts/turns, or change any match/fault/score rule.

## Decisions

### 1. Add a navigation/tactics component that consumes, rather than replaces, current AI inputs

The existing controller continues to capture observations and apply commands. A focused navigation component owns arena graph/cache state and current route intent; the utility evaluator compares route-backed intercept/recovery/positioning options and existing movement abilities. Route output remains a small intent translated to the existing `PlayerInputCommand`, including held/edge inputs needed for `grab`, jump, dash, and the existing jump-plus-down platform drop.

**Alternatives considered:** Replacing `AIController` or adding a second controller would duplicate ownership and complicate resets; direct `CharacterBody2D` writes would bypass the human movement path. Both are rejected.

### 2. Prefer collision-derived map topology, with a gated authored fallback

After `LevelManager` activates a map, inspect static collision geometry and its existing surface groups/layers to derive support intervals, climbable spans, and candidate transition anchors. Build/cache topology per active arena; never infer a traversable edge merely from nearby points. Validate generated regions and candidate movement transitions against each map in headless scene tests using the real player controller, including walk, jump, wall climb/jump, one-way descent, and dash. At runtime, estimate route costs from the actual movement constants and current resources, and treat them as estimates rather than guaranteed arrival. A failed transition or lack of measured progress invalidates that edge for the current route and triggers bounded replanning.

Automatic extraction is an implementation gate, not an assumption: first inspect the four registered scenes, including `TileMapLayer` collision metadata and climbable surfaces. If extraction misses or misclassifies gameplay surfaces, add the smallest reviewed arena-authored metadata necessary for that geometry, and validate it with the same controller tests. Do not silently use a generic graph for a failed map.

**Alternatives considered:** Fully hand-authored graphs are straightforward but duplicate level geometry and are easy to leave stale; unrestricted runtime physics probing would not prove jump/climb reachability and risks becoming a second physics model. The selected approach combines collision-derived topology with controller-driven transition validation and a visible fallback.

### 3. Score reachable prediction samples by route cost and time, not Euclidean distance

For each usable trajectory sample, the planner obtains a route from the current region and estimates route time from movement type, arena speed multiplier, current movement state, stamina, and dash/jump availability. The evaluator combines route time, balloon sample time, uncertainty, route hazards, resource cost, and existing style/difficulty weights. It prefers a reachable sample before its estimated contact time; if none qualifies, it selects a safe recovery/positioning intent and replans on the next observation. The short existing balloon horizon is used incrementally: the CPU updates toward the next useful zone rather than extrapolating beyond prediction confidence.

On the rival's turn, use the same predicted path and graph to select an advantageous reachable future position. Incorporate observed rival location/tendencies and existing priority/collision rules only as route costs. A route may avoid collision risk or contest space, but the game alone applies any physical push.

**Alternatives considered:** Continue selecting the nearest balloon point, which ignores obstacles and is the current limitation; or extend balloon prediction to claim long-range certainty, which is unsupported by the current bounded predictor. Both are rejected.

### 4. Bound replanning and detect stalls from observed progress

Cache a route until its target, arena, match turn, movement/resource state, or route validity changes. Maintain a small match-local progress window per active route edge; if position fails to approach the next anchor for a bounded number of decisions, mark that edge temporarily unusable and search alternatives. Clear this state on round/source/arena boundaries. Do not create an unbounded navigation history or persist player information.

**Alternatives considered:** Recompute the entire graph and route every physics frame, which wastes work, or keep issuing the same command until it eventually works, which can create loops. Both are rejected.

### 5. Treat downward contacts as existing outcomes, not an additional action

Add authoritative downward-warning owner and repeated-fault state to the immutable observation only if the existing fields/signals cannot support the policy. Keep all values sourced from `MatchManager`/`BalloonController`; do not infer confirmed faults from trajectory alone. A hypothetical future contact direction remains an estimate unless the game exposes a read-only contact-result prediction that is verified against real contacts. The evaluator may prefer a safer reachable contact position when the existing same-player repeated-fault penalty is at risk; it must not claim a safe “down touch” or write the fault counter.

**Alternatives considered:** Add a down-touch command or make the policy alter the resulting impulse, both of which would introduce mechanics and conflict with current authoritative rules. They are rejected.

### 6. Keep difficulty/style heuristic and physics-neutral

Reuse `AIConfiguration` and `AIOpponentMemory`. Difficulty changes route sample selection, risk tolerance, and resource priority; existing styles weight defensive recovery, balanced interception, aggressive but legal positioning, or adaptive use of bounded current-match estimates. All levels share the same graph, collision physics, turn eligibility, and player capabilities. No claim of ML is made.

**Alternatives considered:** Increasing speed, changing physics, or random action noise to simulate skill are rejected because they create unfair advantages or illegal moves.

## Risks / Trade-offs

- [Collision geometry differs across static shapes and tile layers] → Audit all four registered arenas first; require extraction coverage and controller-backed transition tests; use explicit metadata only for validated gaps, otherwise disable navigation safely for that arena.
- [Travel-time estimates diverge from real movement under collisions or variable state] → Treat reachability as estimated, observe actual progress, invalidate failed edges, replan, and never write estimated state into the controller.
- [Dash, climb stamina, jump-release gating, and platform-drop edges are stateful] → Generate commands through the shared input provider and add controller-level tests for each transition and reset boundary.
- [Opponent interaction may produce unintended contacts/faults] → Keep authoritative turn/contact checks in place, avoid deliberate out-of-turn contact paths, and let existing collisions/rules resolve any physical overlap.
- [Repeated downward-fault state is not currently in `AIObservation`] → Add only immutable authoritative fields or a read-only owner query if needed; until exposed, the CPU must not claim awareness of that state.
- [A parallel active change plans to remove the AI] → Resolve `remove-legacy-ai-implementation` before code work; never run its contradictory deletion tasks while implementing this capability.
- [The previous AI change is incomplete and its ML work is blocked] → Keep those ML/runtime tasks blocked; this proposal consumes the existing heuristic baseline and does not change their completion state.

## Migration Plan

1. Reconcile the conflicting active removal change and record the tactical change as its replacement for CPU-related work; preserve unrelated two-player cleanup tasks only if still applicable.
2. Audit current map collision metadata and prototype topology extraction without changing gameplay code. Establish per-arena extraction and controller-transition test criteria; choose explicit fallback metadata only for demonstrated gaps.
3. Implement geometry representation and route graph, then route validation and deterministic planner tests before connecting utility decisions.
4. Integrate route-backed actions into the existing command/observation loop; add match-local stall handling and authoritative downward-risk observations only where required.
5. Run focused unit/scene tests, then complete offline matches against the CPU on all four registered arenas and all current styles/difficulties. Reconcile AI docs and retain the prior safe heuristic as fallback if navigation fails.

Rollback removes/disables only the navigation/tactical layer and restores the current heuristic evaluator while preserving the existing typed input boundary, predictor, movement controls, match rules, and local two-player default.
