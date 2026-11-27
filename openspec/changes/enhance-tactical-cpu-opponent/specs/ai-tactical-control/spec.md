# Spec Delta

## Purpose

Defines how the offline heuristic CPU navigates the selected arena and chooses useful, physically reachable movement throughout a match while the existing player controller and match systems remain authoritative.

## ADDED Requirements

### Requirement: Arena navigation represents real traversable geometry
The CPU SHALL use an arena-specific representation of support regions and traversable transitions, derived from the selected map where reliable and otherwise supplied by reviewed minimal arena metadata.

#### Scenario: An arena is selected
- **WHEN** a match activates a registered arena
- **THEN** the CPU uses navigation data for that arena and does not reuse geometry from a previously selected map

#### Scenario: Geometry cannot be represented reliably
- **WHEN** map geometry cannot be converted into a validated navigation representation
- **THEN** the CPU reports navigation as unavailable for that arena and uses only an explicitly reviewed fallback or a safe non-contact behavior

#### Scenario: A transition is generated
- **WHEN** two navigation regions appear geometrically close
- **THEN** the CPU includes a transition only when the corresponding movement is physically validated, not from proximity alone

### Requirement: Navigation transitions respect player movement capabilities
The CPU SHALL plan only transitions that the shared player controller can perform with its actual movement rules, current position, and available resources.

#### Scenario: Planning a route
- **WHEN** the CPU evaluates a candidate route
- **THEN** walking, jumping, climbing, descending, or dashing appears only as a transition that the current player abilities and arena geometry can support

#### Scenario: A required resource is unavailable
- **WHEN** a route requires a dash, climb stamina, or jump state that is unavailable
- **THEN** the CPU rejects that route or selects a feasible alternative without fabricating the resource

### Requirement: Interception accounts for route reachability and time
When the CPU is eligible to contact the balloon, it SHALL choose an intercept using predicted balloon motion and the estimated time and feasibility of reaching candidate positions through arena routes.

#### Scenario: A nearby intercept is unreachable
- **WHEN** the geometrically nearest predicted balloon point cannot be reached through a valid route in time
- **THEN** the CPU selects a feasible alternative or reports that no reliable intercept exists instead of moving directly toward the unreachable point

#### Scenario: The trajectory is uncertain
- **WHEN** the predictor marks the candidate trajectory uncertain
- **THEN** the CPU avoids treating the estimate as a guaranteed contact and chooses a conservative recovery or positioning action

### Requirement: Movement executes through the shared controller
The CPU SHALL express movement, jump, climb, platform descent, and dash intent through the existing player input path and SHALL NOT directly change player position, velocity, collision state, or match outcome.

#### Scenario: A planned route is executed
- **WHEN** the CPU follows a route transition
- **THEN** the shared player controller and physics determine the resulting movement and collisions

#### Scenario: A movement intent is reset
- **WHEN** the match, round, input source, or selected arena changes
- **THEN** stale route intent and one-shot action edges are cleared before new movement is issued

### Requirement: Blocked routes trigger bounded recovery
The CPU SHALL detect when movement is not making progress toward its current route target and SHALL replan or select another safe action without repeating an ineffective command indefinitely.

#### Scenario: A route becomes blocked
- **WHEN** a new obstacle, collision, or failed transition prevents route progress
- **THEN** the CPU invalidates or revises the route and evaluates available alternatives

#### Scenario: No alternative route is available
- **WHEN** all known routes are blocked or invalid
- **THEN** the CPU stops issuing the blocked transition and reports a safe recovery or wait decision

### Requirement: The CPU remains purposeful on the opponent's turn
When the rival is the expected balloon toucher, the CPU SHALL continue to observe the match and reposition toward a useful future recovery area without deliberately attempting an out-of-turn balloon contact.

#### Scenario: The rival has the turn
- **WHEN** the match is active and the rival is the expected toucher
- **THEN** the CPU selects a reachable strategic position based on the projected trajectory and arena routes rather than waiting motionless or retreating to an arbitrary edge

#### Scenario: The expected toucher changes
- **WHEN** authoritative match state changes the expected toucher
- **THEN** the CPU discards incompatible contact intent and evaluates the new situation

### Requirement: Rival interaction uses only existing physical behavior
The CPU SHALL consider rival position and existing player-to-player collision and priority behavior when choosing routes, while leaving collision response and displacement to the game physics.

#### Scenario: A route passes near the rival
- **WHEN** multiple feasible routes exist and one creates a collision or obstruction risk
- **THEN** the CPU may prefer a safer route when that does not make balloon recovery materially worse

#### Scenario: The CPU pressures an opponent
- **WHEN** the CPU chooses a position that may contest the rival
- **THEN** it uses ordinary movement and existing collisions only, without generating a new attack, forced push, or artificial fault

### Requirement: Downward-hit risk follows authoritative rules
The CPU SHALL account for observable authoritative downward-hit warning and repeated-fault state when evaluating risky contact positions, without introducing a separate down-touch action or changing fault, replay, penalty, or scoring rules.

#### Scenario: A downward-hit warning is active
- **WHEN** the existing match system reports an active downward-hit warning
- **THEN** the CPU treats it as an authoritative risk state and chooses only movement consistent with the current turn and contact rules

#### Scenario: The CPU has a prior consecutive downward fault
- **WHEN** authoritative state reports a prior consecutive downward fault for the CPU
- **THEN** its utility decision accounts for the existing point penalty risk and prefers a viable safer position when one exists

#### Scenario: A future contact outcome is uncertain
- **WHEN** the game cannot authoritatively determine the result of a hypothetical future contact
- **THEN** the CPU labels the assessment as an estimate and does not claim that a fault or safe hit is guaranteed

### Requirement: Difficulty and style change tactical priorities only
The CPU SHALL apply configured difficulty and play style to route anticipation, risk preference, and resource prioritization without altering player physics, balloon physics, or authoritative match rules.

#### Scenario: Difficulty changes
- **WHEN** two difficulty levels evaluate the same valid observation
- **THEN** their tactical priorities may differ while their movement limits, available abilities, and rules remain identical

#### Scenario: Style changes
- **WHEN** defensive, balanced, aggressive, or adaptive style is selected
- **THEN** route and positioning priorities reflect that style while illegal contact and physically impossible transitions remain excluded

### Requirement: Tactical behavior remains offline and distinct from learning
The CPU SHALL make tactical decisions locally using the existing heuristic architecture and SHALL NOT require a model, training package, network service, or Internet connection.

#### Scenario: Normal CPU match starts offline
- **WHEN** a player starts a human-versus-CPU match without optional research components
- **THEN** navigation and tactical decisions operate locally and do not start an external process or network connection

#### Scenario: The CPU adapts within a match
- **WHEN** the configured adaptive style has sufficient current-match observations
- **THEN** it may adjust heuristic priorities using bounded rival estimates without claiming persistent or machine-learned behavior
