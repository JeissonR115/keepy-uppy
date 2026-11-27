# Proposal

## Why

The initial selector offers no way to review the rules before choosing a mode. The rules should be visible before play and accurately describe the current scoring behavior, including the 1.5-second downward-hit window.

## What Changes

- Add a `GAME RULES` option to the initial selector that opens a readable rules screen and returns to the selector without starting a match or changing the selected mode.
- Present the current rules: valid turns alternate; a valid ground-ending rally awards the point to the last player who touched the balloon; a ground contact without a valid touch awards the point to the opponent of the opening server; and an out-of-turn touch awards the point to the opponent.
- Explain the existing downward-hit rule: if the balloon reaches the scoring floor within 1.5 seconds, the first same-player fault replays without a point; a consecutive downward fault by that player deducts one point (not below zero) and gives the next serve to the opponent.
- Correct the `round-scoring` specification to match the existing implementation. Do not change gameplay, scoring, or physics. Update the UI module documentation for the new screen and verify the match-module documentation remains accurate, updating it only if needed.

## Capabilities

### New Capabilities

- `game-rules-menu`: access and presentation of current gameplay rules from the initial selector.

### Modified Capabilities

- `round-scoring`: align the ground-contact winner and downward-hit confirmation window and penalty scenarios with the current runtime behavior.

## Impact

The change affects the initial menu scene and script, a focused menu test, `docs/modules/ui.md`, and the `round-scoring` OpenSpec capability. The existing `docs/modules/match.md` already states the 1.5-second window and last-valid-toucher scoring; update it only if implementation or wording changes make it inaccurate. No new dependencies or gameplay changes are intended. New UI copy will follow the existing English menu labels.
