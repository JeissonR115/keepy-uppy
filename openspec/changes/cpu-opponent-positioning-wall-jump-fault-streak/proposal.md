# Proposal

## Why

When the CPU is waiting for the opponent's turn, it mainly evades an immediate balloon threat instead of moving to a useful, safe staging position. The generated navigation graphs are based on standing surfaces and do not provide explicit wall-contact anchors for routes that rely on wall jumps. The repeat downward-fault penalty is also unreachable in normal play because each accepted contact clears the counter before a replayed fault can be counted.

## What Changes

- Give both the regular GDScript match CPU and Test CPU mode a safe staging behavior during the opponent's turn. Use the predicted balloon trajectory and reachable navigation positions where available to prepare for the next turn while keeping the CPU outside the balloon-contact safety envelope. Turn gating remains authoritative: positioning must not register a normal or dash contact out of turn.
- Generate wall-contact navigation anchors from each arena's collision geometry and player clearance. Add wall-jump transitions only when a probe using the existing player physics reaches the intended supported destination.
- Preserve the same player's downward-fault streak across the replay's required valid serve/contact. Apply the existing one-point deduction on that player's second consecutive downward fault, without changing its 1.5-second confirmation window or other scoring outcomes. Clear the streak on an ordinary completed point, a different fault, or a new match.
- Correct the `round-scoring` requirement that still documents a two-second window; the runtime and intended rule use 1.5 seconds.
- Keep changes limited to GDScript, generated navigation data, focused tests, and directly related documentation; add no dependencies or alter movement physics.

## Capabilities

### New Capabilities

### Modified Capabilities

- `cpu-test-mode`: CPU positioning during the opponent's turn must be useful, reachable, and safe; navigation must support verified wall-jump routes.
- `cpu-ai-bridge`: CPU brain actions must preserve the safe opponent-turn gate, and per-arena navigation graphs must represent geometry-derived wall-contact anchors and physically verified wall-jump transitions.
- `round-scoring`: document the 1.5-second downward-hit window and make the existing consecutive same-player fault penalty reachable across point replays.

## Impact

Likely areas include `LocalBrain` and `TestCPUBrain` rival-turn decisions, CPU contact suppression, the geometry-based navigation node and edge generators, `NavGraphBrain`, bundled arena graph JSON and the Test CPU visualization, plus `MatchManager` fault-streak lifecycle. Tests should verify safe positioning and contact suppression during the opponent's turn, wall-jump routes against real arena geometry, first-fault replay, second same-player fault deduction, and streak reset conditions. The existing player and balloon physics, local two-player controls, turn order, and 1.5-second rule remain unchanged.
