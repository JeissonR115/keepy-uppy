# Proposal

## Why

The project already has an offline heuristic opponent, typed commands through the shared player controller, immutable match observations, balloon trajectory estimates, utility scoring, and match-local rival statistics. Its current policy nevertheless chooses interception by geometric distance, moves only horizontally, and retreats to an arena edge when it is not the expected toucher; it has no route model for platforms or climbable walls, no reachability-aware intercept, and no tactical recovery from a blocked or ineffective route. This change builds on that existing baseline so the CPU can navigate and make useful decisions throughout a match without training or changing game physics.

## What Changes

- Add tactical movement planning that reuses `AIController`, `AIObservation`, `AITrajectoryPredictor`, `AIUtilityEvaluator`, `AIConfiguration`, `AIOpponentMemory`, `PlayerInputCommand`, and the existing `PlayerController`; do not add a parallel input or movement system.
- Build and validate arena navigation from the currently selected map's collision geometry where reliably possible. Represent reachable platform regions, endpoints, climbable surfaces, and transitions; validate walking, jumping, climbing, descending, and dash edges against actual controller capabilities. Use explicit per-arena metadata only as a documented fallback where geometry cannot be extracted reliably.
- Choose reachable balloon-intercept and recovery routes using predicted trajectory, estimated travel time, movement state/resources, surfaces, and hazards. Replan when the target or route changes, detect blocked/stalled routes, and avoid repeated ineffective movement.
- Continue useful play while the rival has the turn by repositioning toward likely future recovery zones, accounting for the rival and existing player-to-player collision/priority mechanics. Interference is limited to positioning and normal movement; no new attack, forced collision, or rule bypass is introduced.
- Extend utility decisions for route choice, jump, climb, dash, wait, recovery, and safe positioning. Difficulty and existing styles adjust anticipation/risk priorities only; no physics or rule advantage is allowed.
- Treat downward-directed contacts according to the existing authoritative warning, replay, and repeated-fault rules. There is no separate “down touch” input/action in the current code; do not add one or change scoring. Use authoritative history where available and label any future-contact assessment as an estimate.
- Add automated arena coverage, deterministic route/decision tests, full-match checks on all registered arenas, and updated AI documentation. Keep training, ML, and inference out of scope.
- **Before implementation, reconcile** the active `remove-legacy-ai-implementation` change, whose remaining plan conflicts by deleting the CPU. Do not execute its removal tasks against this requested opponent. Keep `implement-hybrid-ai-opponent` ML/runtime tasks blocked unless a separately measured case justifies them; this proposal is a heuristic extension, not evidence of learning.

## Capabilities

### New Capabilities
- `ai-tactical-control`: Reachability-aware, rule-safe CPU navigation, interception, recovery, repositioning, and use of existing player movement abilities across registered arenas.

### Modified Capabilities

None. Existing `player-control`, `balloon-interaction`, and `round-scoring` remain authoritative and are not changed by this proposal. The existing `ai-opponent` behavior is defined in the still-active `implement-hybrid-ai-opponent` change; this capability covers the distinct tactical navigation layer rather than duplicating its input, observation, prediction, or utility systems.

## Impact

- Runtime touchpoints: `src/models/ai/ai_controller.gd`, `ai_observation.gd`, `ai_utility_evaluator.gd`, `ai_action.gd`, `ai_configuration.gd`, and the existing command-source/player-controller path. New navigation components should be added only if the geometry audit justifies them.
- Arena touchpoints: `src/managers/level_manager.gd`, `src/resources/arena_data.gd`, the registered arena scenes/resources, and physics queries against the active map.
- Rules and evidence: read-only state from `MatchManager`/`BalloonController`, the existing downward-fault signals/state, current opponent memory, and authoritative episode/benchmark records.
- Tests and docs: focused AI/navigation and scene-level tests, plus reconciled `AI_ACTION_SPECIFICATION.md`, `AI_DATA_DICTIONARY.md`, `AI_INTEGRATION_ARCHITECTURE.md`, `AI_IMPLEMENTATION_ROADMAP.md`, and `AI_INTEGRATION_AUDIT.md`.
- No new runtime dependency, network service, model, scoring change, or physics change is proposed. Map geometry extraction feasibility is an explicit early implementation gate; unreliable automatic extraction must fail visibly and use only a reviewed, minimal arena-authored fallback.
