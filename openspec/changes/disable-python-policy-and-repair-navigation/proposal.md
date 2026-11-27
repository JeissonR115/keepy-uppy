# Proposal

## Why

The normal match flow can launch a Python policy and exposes its connection status, although the CPU should now be controlled only by GDScript. The bundled per-arena navigation JSON is schema-checked but not checked against collision geometry or actual player movement, so it can contain blocked, unreachable, or missing transitions.

## What Changes

- Remove Python policy startup, inference/action communication, reconnect controls, and the Python status indicator from playable game flows; keep any training-only tooling out of gameplay and document its explicit, non-automatic entry point.
- Generate or validate navigation nodes from each arena's actual walkable collision geometry rather than manually placed points.
- Give each directed edge an explicit movement type and include it only after confirming that the current player physics can execute it, including falling through one-way platforms with down+jump.
- Diagnose isolated nodes and unreachable graph regions; show per-arena node/edge counts and graph layers in the existing Test CPU dashboard for visual verification.
- Keep CPU decisions in GDScript, including turn and downward-hit safeguards and balloon trajectory prediction that accounts for arena surfaces and rebounds.
- Correct the stale scoring spec: implementation and this request use a 1.5-second downward-hit window; no runtime scoring or physics rule is changed.

## Verification Finding Requiring Clarification

The existing repeat-fault penalty is not reachable through the normal replay flow. `MatchManager.resolve_pending_contacts()` resets `consecutive_downward_fault_count` on every accepted hit, while each downward-hit fault requires an accepted hit and replays the point. The first fault sets the counter to one, but the next replay's required hit clears it before another fault can increment it. The focused gameplay test reproduces this; the scoring handler itself deducts a point when its counter reaches two.

No scoring behavior has been changed. Please confirm whether the fault streak should persist across the replay's required hit so a second consecutive same-player fault can trigger the documented deduction, or whether the existing reset behavior is intentional.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `cpu-ai-bridge`: remove Python-policy control from game flows and strengthen the arena navigation graph contract while preserving isolated, explicitly invoked headless tooling where it is still needed for training.
- `cpu-test-mode`: require geometry-valid routes, useful reachability diagnostics, and GDScript decisions that respect turns and downward-hit rules.
- `cpu-test-debug-ui`: expose per-arena graph metrics and reachability diagnostics alongside the existing visual layers.
- `round-scoring`: align the documented downward-hit window with the existing 1.5-second implementation; scoring behavior remains unchanged.

## Impact

- Godot match/menu and HUD integration currently starts `PythonPolicyMatchCoordinator` and displays `PythonStatusButton`; these Python runtime/UI paths will be removed from gameplay.
- `CPULevelGeometryExporter`, `NavGraph`, `NavGraphRepository`, `NavGraphBrain`, the bundled `data/nav_graphs/*.json`, and Test CPU diagnostics/dashboard will gain geometry-derived generation or verification and physics-based transition validation.
- Extend focused Godot tests for wall obstruction, one-way-platform drop-through, reachability, movement feasibility, turn/fault safeguards, and all four arena graphs; run existing tests and the source-line-limit check.
- No new dependencies, changes to movement/scoring rules, or changes to local two-player controls.
