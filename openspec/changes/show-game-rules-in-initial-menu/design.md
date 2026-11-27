# Design

## Context

See `proposal.md` for motivation and the spec deltas for observable behavior. `PlayerCountMenu` is a paused `CanvasLayer` with a keyboard navigator, a fixed list of initial options, and an existing arena-selection subpanel. The UI module documentation describes the initial selector but not a rules screen. The current match documentation already reflects runtime scoring and the 1.5-second downward-hit window; the main `round-scoring` spec does not.

## Goals / Non-Goals

**Goals:**
- Keep the rules accessible before a play mode or arena is selected.
- Reuse the initial menu's visual and keyboard-navigation patterns.
- Keep the displayed wording and the `round-scoring` contract aligned with runtime behavior.

**Non-Goals:**
- Change scoring, turn handling, warning timers, physics, match flow, or local multiplayer.
- Add localization infrastructure or dependencies.

## Decisions

### Use a dedicated subpanel inside the initial menu

Add a `GAME RULES` option and a scrollable rules panel with a back control, using the existing menu `CanvasLayer` and keyboard navigator. Model opening, confirming, and canceling it alongside the existing arena-selection subpanel so the player returns to the initial selector without starting a match.

Alternative: place all rule text directly on the initial selector. This is rejected because the selector already uses a compact scrolling panel; long explanatory text would crowd the mode choices.

### Treat runtime behavior as the source for rule copy

Describe the last valid toucher as the point winner after a valid rally, the opponent of the opening server as winner when no valid touch occurred, and the opponent as winner on an out-of-turn touch. Describe the downward-fault window as 1.5 seconds, with a replay on the first fault and a one-point deduction for the same player's consecutive fault. The scoring implementation and `docs/modules/match.md` already match these values; update the `round-scoring` delta to correct its stale two-second/opponent-scoring scenarios and update `docs/modules/ui.md` to describe the added screen.

Alternative: follow the existing main spec verbatim. This is rejected because it disagrees with the runtime and would make the menu misstate the rules. No gameplay code is to be changed.

### Keep the rules copy consistent with the existing UI

Use the menu's existing English labels and present the rules as short, scrollable text sections. Keep the copy in the rules panel's content rather than deriving it from live match state, since the rules are static and must be available before a match starts.

Alternative: add a new localization system or dynamic rule model. This is out of scope and unnecessary for the current fixed rule set.

## Risks / Trade-offs

- [The copy can drift from future scoring changes] → Keep the menu test focused on the key outcomes and update the rules spec and copy together with any scoring-rule change.
- [The additional selector option makes the initial menu taller] → Retain its existing scroll behavior and verify mouse and keyboard access.
- [The rules panel can accidentally start or mutate a match if it reuses selection callbacks] → Give it independent open/back handling and test that match state and play-mode selection are unchanged.
