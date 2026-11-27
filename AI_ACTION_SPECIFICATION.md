# Keepy Uppy AI Action Specification

## Status

The typed input-source contract, bounded trajectory predictor, deterministic utility evaluator, in-process `AIController`, bounded match-local opponent memory, offline reference-episode runner, and non-ML reference benchmark are implemented. The main menu offers an opt-in human-versus-AI mode; local two-player remains the default. All policies described here are GDScript heuristics, not trained or learning models. Training and local model inference remain future work. The optional read-only dashboard is implemented separately and is disabled by default; see `AI_DASHBOARD_SPECIFICATION.md`.

## Existing control vocabulary

`PlayerActionCatalog` defines seven actions for each local player: `left`, `right`, `up`, `down`, `jump`, `dash`, and `grab`. `PlayerInputReader` delegates its existing controller-facing queries to a typed source. The default `PlayerKeyboardInputSource` reads the existing remappable Input Map:

- `horizontal_intent()` returns the left/right axis.
- `vertical_intent()` returns the up/down axis.
- `jump_held()` reads the jump held state.
- `is_just_pressed(ACTION_JUMP)` and `is_just_pressed(ACTION_DASH)` detect edges.
- `is_pressed(ACTION_GRAB)` reads the grab held state.
- `dash_direction(horizontal_input)` combines horizontal and vertical intent.

Those are current reader methods. `AIController` evaluates a fresh observation and prediction every 0.05 seconds while gameplay input is accepted, then submits one command through the P2 command source. The controller continues to own all movement and collisions.

## Implemented command payload

`PlayerInputCommand` carries:

| Field | Type / range | Physical meaning | Duration |
|---|---|---|---|
| `horizontal`, `vertical` | `float`, clamped to `[-1, 1]` | Continuous directional intent; vertical also supports dash, climb, and platform-drop combinations. | Hold until the next command. |
| `held_actions` | `PackedStringArray` of action suffixes | Held states such as `jump`, `down`, and `grab`. | Hold until the next command. |
| `just_pressed_actions` | `PackedStringArray` of action suffixes | Press edges such as `jump` and `dash`. The provider consumes each edge once. | Emit once; never replay a stale edge. |
| `just_released_actions` | `PackedStringArray` of action suffixes | Release edges for the input-reader contract. | Emit once. |

`PlayerCommandInputSource.submit()` copies the command and clamps its axes. A neutral command has zero axes and empty action arrays. It does not teleport or instantly cancel existing momentum; the normal movement controller decelerates according to its current physics. `reset_for_round()` clears the current command and pending edges.

`MatchManager.MatchMode` defaults to `LOCAL_TWO_PLAYER`; the playable `AIController` remains restricted to P2 in `HUMAN_VS_AI`. The menu exposes both modes. The offline `AIReferenceEpisodeRunner` is a separate, explicit harness that can attach the same typed command source to either player's `PlayerInputReader`; it does not change the normal AI ownership gate or menu behavior. The utility policy defaults to normal difficulty and balanced style.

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

## Navigation route semantics

`AINavigationPlanner.plan()` performs deterministic lowest-cost search over arena surface IDs and only follows transitions marked as validated. It rejects disconnected targets, unsupported action kinds, dash transitions when dash is unavailable, and climb transitions whose stamina requirement exceeds the observation's current value. Edge cost uses the arena-adjusted run speed, transition distance, movement type, resource constraints, and an optional hazard penalty. Equal-cost queue entries and outgoing edges use stable ID ordering. For off-turn recovery, the evaluator combines route travel time with the candidate support point's estimated distance from future balloon samples, expressed using the controller's current run-speed constant. Rival distance and bounded opponent tendencies are additional costs only; they do not choose an unreachable target or enable contact. The geometry builder creates touching walk links and conservative jump, one-way drop, and climb candidates from overlapping support regions and controller capability bounds. Representative generated transitions and all command types are exercised through `PlayerController`; a candidate edge is not a guarantee of success in every dynamic state, and stalled edges are temporarily invalidated. Dash and wall-jump remain command types but are not inferred as arena graph edges. A stationary first serve has no moving-contact deadline, so the CPU can route to a nearby serve point even when the balloon has no predicted travel time.

`command_for_transition()` maps a chosen route step to `PlayerInputCommand`: walk uses the horizontal axis, jump/wall-jump add a jump hold and press edge, climb holds grab and supplies vertical intent, drop combines jump with down, and dash uses a one-shot dash edge plus direction. The shared input source replaces the prior command on submission and is reset on round/source boundaries, so route intent cannot preserve stale one-shot edges. Planning returns estimates only; the controller and physics own resulting position, velocity, collision, and contact.

The following are policy goals, not controller methods or Input Map actions:

- **Receive/intercept:** estimate a safe position to meet the balloon when P2 is the expected toucher.
- **Return/attack:** select a safe contact position and approach direction when P2 is expected to touch.
- **Recover/defend:** move toward a useful position after the hit or while the opponent has the turn.
- **Wait:** remain out of the opponent's likely contact path and avoid issuing an out-of-turn hit.
- **Adapt:** adjust policy weights from bounded estimates of observed rival movement, positioning, jump, dash, and response behavior. These are recent match-local statistics, not a trained model.

`AIUtilityEvaluator` scores receive/intercept, return, recovery, wait, and eligible jump/dash candidates for the side named by the observation. Match mode, gameplay input, expected toucher, balloon contact arming, and prediction status are hard filters before contact actions are scored. A stationary prediction is usable for the controlled side's own first serve; if a target is elevated, a jump-intercept receives priority. On the other player's turn, recovery route-searches reachable positions under likely future balloon samples. Rival proximity and bounded current-match estimates affect route cost only; the policy emits movement/recovery intent and does not seek out-of-turn contact. Uncertain trajectories suppress deliberate contact and leave recovery/wait available.

`AIConfiguration` offers easy, normal, hard, and expert difficulty plus defensive, balanced, aggressive, and adaptive styles. Difficulty changes prediction-time and resource-use weights; styles change recovery preference, resource cost, and return priority. Adaptive uses the balanced baseline until at least eight current-match observations are available, then adjusts selected priorities using bounded rival estimates. None of these settings changes movement or balloon physics. The menu currently uses the normal/balanced defaults.

## Safety and legality

- **Current authority:** `MatchManager.match_state`, `accepting_gameplay_input`, and `expected_balloon_player` govern match state/input/turn. `BalloonController` separately checks contact arming, setup overlap, cooldown, and contact type.
- **Current limitation:** there is no public legal-action mask or `can_touch_balloon` query. Geometric range and predicted contact time are estimates only.
- **Implemented policy behavior:** emit wait when the match is not `ACTIVE`, gameplay input is unavailable, or the mode is not human-versus-AI; attempt deliberate contact only when P2 is expected to touch and the predictor yields an actionable estimate. On P1's turn, route toward a likely future recovery position without issuing deliberate contact intent.
- **Reference harness:** the same utility constraints are evaluated against the configured P1 or P2 identity. Defensive, aggressive, and balanced profiles set utility priorities; variable deterministically selects one of those priorities from the episode seed at round boundaries. The runner records both players' observations and commands through their normal input readers.
- **Authoritative fallback:** existing match code still resolves any physical contact and fault. The AI cannot declare its own turn, change expected toucher, score, award a set, or suppress a contact.
- **Future API:** if exact pre-action validity is needed, add a read-only action mask from the authoritative match/balloon owners and test it against their current rules. Do not copy private cooldown/setup dictionaries into the policy.

## Reset and command timing

- Reset pending `jump_pressed`/`dash_pressed` edges and tactical intent at `round_started` and whenever `MatchManager.balloon_turn_changed` updates the expected player.
- **Implemented:** `PlayerController.reset_for_round()` clears the selected source's axes, held actions, and pending edges; source replacement clears the old and new providers. When enabled, `AIController` immediately clears its submitted command and transient decision/navigation state on `balloon_turn_changed`, then evaluates the new authoritative turn on its next normal decision. This reset does not write match or physics state. Tests cover round reset, match restart, source switching, the controller's jump-until-release gate, and accepted-contact turn transitions. No separate strategic plan or asynchronous source timeout exists yet; their owners must clear state at these same boundaries when introduced.
- **Implemented memory boundary:** a new match (`coin_toss_completed`) and `AIController.activate()` start with empty memory; bounded estimates are retained across rounds and sets, and memory is cleared on deactivation or `match_ended`. No history is persisted.
- `AIController` samples game state on the physics boundary at 20 decisions/second. This cadence is implemented but has not been profiled on target Windows/Linux builds.
- Continuous axes may persist between decisions. One-frame edges may not persist or be replayed after an external timeout/reconnect.
- The in-process provider has no timeout policy. Reconsider timeout/stale-command handling only if a future asynchronous provider is introduced.

## Implementation evidence

- `test_player_input_source.gd` verifies typed axes, held actions, one-shot press/release edges, source ownership, and reset clearing.
- `test_player_command_controls.gd` verifies that P2 commands drive real movement, jump, dash, and climb through `PlayerController`, including combined movement/jump and normal neutral deceleration; it also verifies that P1 remains keyboard-controlled and responds to a remapped key in human-versus-AI mode.
- `test_ai_trajectory_predictor.gd` verifies sampled free-flight projections on all registered arenas, collision uncertainty, a labeled trampoline rebound estimate, and re-prediction after a live contact without predictor-side gameplay mutation.
- `test_ai_utility_evaluator.gd` verifies candidate scores/reasons, hard input/turn/serve filters, difficulty/style priorities, uncertain-intercept recovery, jump/dash commands, and deterministic ties.
- `test_ai_navigation_progress.gd` verifies a stalled edge is invalidated and the planner chooses an alternate route; the utility test verifies uncertain/unavailable recovery uses neutral fallback and unavailable resources do not emit a dash command.
- `test_ai_observation.gd` verifies stable player IDs and authoritative turn values in snapshots; `test_ai_turn_transition.gd` verifies that an accepted contact clears stale command edges and the next decision observes the new turn.
- `test_local_two_player_menu.gd` verifies local mode remains the default and the AI option attaches only a P2 command source.
- `test_ai_match.gd` verifies an offline AI serve, valid contact, and completed match with authoritative outcome resolution.
- `test_ai_reference_opponent.gd` verifies the four reference profiles, seeded variation, P1/P2 harness ownership, turn-safe actions, complete authoritative records, and same-seed command reproducibility.

Focused identity and turn-transition checks (Godot 4.7.2):

```sh
godot --headless --path . --script res://tests/test_ai_observation.gd
godot --headless --path . --script res://tests/test_ai_utility_evaluator.gd
godot --headless --path . --script res://tests/test_ai_turn_transition.gd
```

## Acceptance checks

1. **Verified:** in local mode, both players retain their independent keyboard/remappable behavior; P1 remapping also remains functional in human-versus-AI mode.
2. **Verified:** only P2 receives the command source in the explicitly selected human-versus-AI mode; P1 remains on its normal remappable keyboard source.
3. **Verified:** directional movement, jump held/edge, dash edge, grab/climb, and combined movement/jump use the shared controller path.
4. **Verified:** neutral input uses normal deceleration and does not teleport or rewrite velocity. Scoring remains owned by `MatchManager`.
5. **Verified:** setup/input-disabled states, P1's turn, serves by P1, and uncertain trajectory estimates do not enable deliberate P2 contact. P2's own stationary serve is handled as an elevated jump-intercept.
6. Out-of-turn collisions remain faults handled by `MatchManager`; the policy cannot suppress or override them.
7. **Reset verified:** no old jump/dash edge replays after round reset. Timeout/reconnect behavior remains future work; no external source currently exists.
8. **Verified:** the existing local two-player mode remains the menu default and runs without a model, dashboard, or network listener.

See `AI_DATA_DICTIONARY.md` for observation fields and `AI_INTEGRATION_ARCHITECTURE.md` for the implemented source boundary and remaining proposed components.
