# Keepy Uppy AI Action Specification

## Status

This is a **proposed** contract for a future AI source controlling Player 2. The current project has no AI action API. The actions below describe intent that must pass through the existing `PlayerController`; they are not direct velocity, transform, collision, or scoring commands.

## Existing control vocabulary

`PlayerActionCatalog` defines seven actions for each local player: `left`, `right`, `up`, `down`, `jump`, `dash`, and `grab`. The current `PlayerInputReader` maps those actions to continuous axes and held/edge queries:

- `horizontal_intent()` returns the left/right axis.
- `vertical_intent()` returns the up/down axis.
- `jump_held()` reads the jump held state.
- `is_just_pressed(ACTION_JUMP)` and `is_just_pressed(ACTION_DASH)` detect edges.
- `is_pressed(ACTION_GRAB)` reads the grab held state.
- `dash_direction(horizontal_input)` combines horizontal and vertical intent.

Those are current methods. The typed command below is a proposed adapter contract, not an existing class.

## Proposed command shape

| Field | Type / range | Physical meaning | Duration |
|---|---|---|---|
| `horizontal` | `float`, `[-1, 1]` | Left `-1`, neutral `0`, right `+1`; continuous controller input. | Hold until the next command. |
| `vertical` | `float`, `[-1, 1]` | Up `-1`, neutral `0`, down `+1`; used for dash direction, climb, and one-way platform drop combinations. | Hold until the next command. |
| `jump_held` | `bool` | Continue or release variable-height jump behavior. | Hold only for the chosen jump arc; release explicitly. |
| `jump_pressed` | `bool` edge | One-frame press to enter the current jump buffer. | Emit once, never replay a stale edge. |
| `dash_pressed` | `bool` edge | One-frame request to begin dash. Direction comes from the current axes; if both are zero, current facing is used. | Emit once; `PlayerController` owns the dash duration/cooldown. |
| `grab_held` | `bool` | Hold the current grab action to enter/continue a climb where permitted. | Hold while climbing; release to stop. |

Neutral/wait is `{horizontal: 0, vertical: 0, jump_held: false, jump_pressed: false, dash_pressed: false, grab_held: false}`. A neutral command does not teleport or instantly cancel existing momentum; the normal movement controller decelerates according to its current physics.

## Physical action rules

### Move and stop

- **Current behavior:** horizontal input is read every physics step. The controller accelerates, applies air control, handles momentum, and calls `move_and_slide()`.
- **AI intent:** select horizontal axis `-1`, `0`, or `+1`; fractional values may be used if the future source preserves the current `Input.get_axis()` range.
- **Do not:** write `velocity.x`, global position, or physics state from the policy.
- **Stop:** send neutral horizontal input. The controller brakes according to its existing acceleration/reduction behavior; this is not an instantaneous stop.

### Jump

- **Current behavior:** a jump press is buffered; coyote time is available; variable height depends on holding/releasing jump. Wall jumps and super-jumps use the same controller path.
- **AI intent:** emit `jump_pressed` for one decision edge and set `jump_held` for as long as the chosen jump should remain variable-height. Explicitly clear the edge on the following command.
- **Current conditions:** the controller accepts the buffer only when gameplay input is enabled and jump input is not blocked until release. `reset_for_round()` initializes that block; a future command source must emit a released (`jump_held: false`) state before its first new jump press after reset. A regular jump requires grounded or coyote eligibility; a wall jump additionally depends on nearby wall collision.
- **Current edge case:** `vertical > 0` with `jump_pressed` while on a one-way platform requests platform drop rather than a normal jump.
- **Derived, not an existing API:** “jump available” can be estimated from floor and coyote state, input gating, and jump-buffer/block state. The AI must not treat a prediction as authority.

### Dash

- **Current behavior:** `dash_pressed` is checked when the player is not already in `DASH`, gameplay input is accepted, `dash_available` is true, and `dash_cooldown_timer <= 0`. A zero requested direction falls back to `facing_direction`.
- **AI intent:** emit one dash edge with an axis vector, including diagonal intent when desired. The controller owns freeze, dash duration, collision response, corner correction, refill, afterimages, and dash-rescue opportunities.
- **Current tuning reference:** the dash uses `DASH_TIME = 0.2`, `DASH_SPEED = 300`, `DASH_FREEZE = 0.05`, and `DASH_COOLDOWN = 0.2` in `PlayerMovementConstants`; these are current defaults, not AI action durations.
- **Do not:** repeatedly send dash edges to simulate duration or set `is_dashing`, `dash_timer`, `dash_available`, or `dash_velocity`.

### Climb and wall interaction

- **Current behavior:** grab is held. The controller enters climb only near a `climbable_wall`, with stamina available; vertical intent selects up, down, or idle climbing.
- **AI intent:** hold `grab_held` and choose vertical axis. Release grab to exit. The controller retains wall jump, stamina drain, and collision rules.
- **Do not:** fabricate wall contacts, replenish stamina, or modify collision layers.

### Combined actions

Movement and jump can be combined; directional input also determines a dash vector; grab and vertical input combine for climbing. The controller has an ordered physics path and special dash-jump/corner behaviors. The policy should emit one consistent command per tick rather than competing action objects. Test combinations in the real controller before treating them as supported.

## Strategic goals are not physical actions

The following are policy goals, not controller methods or Input Map actions:

- **Receive/intercept:** estimate a safe position to meet the balloon when P2 is the expected toucher.
- **Return/attack:** select a safe contact position and approach direction when P2 is expected to touch.
- **Recover/defend:** move toward a useful position after the hit or while the opponent has the turn.
- **Wait:** remain out of the opponent's likely contact path and avoid issuing an out-of-turn hit.
- **Adapt:** update a bounded opponent model from observed plays; no such memory currently exists.

A future utility layer selects one strategic goal and converts it into the physical command above. It must not bypass `PlayerController`.

## Safety and legality

- **Current authority:** `MatchManager.match_state`, `accepting_gameplay_input`, and `expected_balloon_player` govern match state/input/turn. `BalloonController` separately checks contact arming, setup overlap, cooldown, and contact type.
- **Current limitation:** there is no public legal-action mask or `can_touch_balloon` query. Geometric range and predicted contact time are estimates only.
- **Required policy behavior:** emit neutral/wait intent when the match is not `ACTIVE` or gameplay input is not accepted; attempt a deliberate balloon contact only when P2 is expected to touch; do not intentionally enter contact range on P1's turn.
- **Authoritative fallback:** existing match code still resolves any physical contact and fault. The AI cannot declare its own turn, change expected toucher, score, award a set, or suppress a contact.
- **Future API:** if exact pre-action validity is needed, add a read-only action mask from the authoritative match/balloon owners and test it against their current rules. Do not copy private cooldown/setup dictionaries into the policy.

## Reset and command timing

- Reset pending `jump_pressed`/`dash_pressed` edges and tactical intent at `round_started` and at a new match.
- Initialize match-scoped adaptation memory on `coin_toss_completed`, retain bounded match-local statistics across points/sets, and clear at `match_ended`.
- Sample game state on the physics boundary. Current project tests assume the default 60 Hz physics rate; a 20 Hz strategic decision rate is a proposed starting point to profile.
- Continuous axes may persist between decisions. One-frame edges may not persist or be replayed after an external timeout/reconnect.

## Acceptance checks for future implementation

1. With the local source selected, both players retain their current independent keyboard/remappable behavior.
2. With the AI source selected, only P2 receives policy commands and P1 remains controlled by its normal input source.
3. Directional movement, jump press/hold/release, dash edge/fallback, grab/climb, and combinations use the current controller's physics and pass focused movement tests.
4. Neutral input does not teleport, rewrite velocity, or alter scoring.
5. In setup, round-over, complete, and non-turn states, the AI does not intentionally issue a balloon-contact action.
6. Out-of-turn collisions remain faults handled by `MatchManager`; the policy cannot suppress or override them.
7. Test edge clearing across reset, timeout, and process restart so no old jump/dash command executes twice.
8. The existing local two-player mode still works with no AI process, model, or network listener.

See `AI_DATA_DICTIONARY.md` for observation fields and `AI_INTEGRATION_ARCHITECTURE.md` for the proposed source boundary.
