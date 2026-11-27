# Spec Delta

## Purpose

Provides an optional offline Player 2 opponent that observes the live match, predicts balloon movement, and issues strategic intent through the existing movement system.

## ADDED Requirements

### Requirement: Explicit AI match mode
The game SHALL offer an explicitly selected human-versus-AI mode that assigns AI commands to Player 2 only and preserves local two-player keyboard play as the default.

#### Scenario: Start the default match
- **WHEN** a player starts the existing local match mode
- **THEN** both players retain their independent remappable keyboard controls and no AI runtime is started

#### Scenario: Start a human-versus-AI match
- **WHEN** a player selects the AI mode
- **THEN** Player 1 remains under its normal input source and only Player 2 receives AI commands

#### Scenario: AI mode is unavailable or disabled
- **WHEN** the player uses local two-player mode without an AI model, worker, or dashboard installed
- **THEN** the game remains playable without starting an external process or opening a network listener

### Requirement: AI uses the authoritative movement path
The AI SHALL express continuous and edge-triggered input intent through the same movement behavior used by a human player and SHALL NOT directly change player physics or match outcomes.

#### Scenario: AI moves, jumps, dashes, or climbs
- **WHEN** the AI selects movement, jump, dash, or grab intent
- **THEN** the normal player movement and collision behavior determines the resulting motion

#### Scenario: AI emits a one-shot action
- **WHEN** the AI emits a jump or dash press
- **THEN** that edge is consumed once and is cleared across subsequent decisions and round resets

#### Scenario: Match input is not accepted
- **WHEN** the match is setting up, resolving a round, complete, or otherwise not accepting gameplay input
- **THEN** the AI emits no new gameplay action

### Requirement: AI decisions use a versioned state observation
The AI SHALL decide from a physics-boundary snapshot of both players, the balloon, match authority, and selected arena, using stable values rather than mutable engine objects.

#### Scenario: Build a current observation
- **WHEN** the AI evaluates a decision
- **THEN** its observation identifies the current match state, expected toucher, player movement and resources, balloon state, and arena bounds

#### Scenario: Match state changes during decision processing
- **WHEN** a previously captured observation no longer describes the active match or round
- **THEN** the AI discards its stale tactical intent and does not apply stale one-shot actions

### Requirement: Balloon prediction reflects current game physics
The AI SHALL estimate balloon path, intercept location, and time to scoring ground using the active balloon parameters and arena geometry, and SHALL label predictions as estimates rather than authoritative outcomes.

#### Scenario: Predict motion in the active arena
- **WHEN** the AI evaluates an airborne balloon
- **THEN** its prediction accounts for current velocity, gravity, drag, speed limits, and relevant arena contacts

#### Scenario: Prediction crosses a gameplay surface
- **WHEN** a projected path encounters a surface with bounce, trampoline, or other relevant interaction
- **THEN** the estimate accounts for that interaction or reports the affected prediction as uncertain

#### Scenario: Physics configuration changes
- **WHEN** the selected arena or balloon physics parameters change
- **THEN** subsequent estimates use the new active values rather than fixed assumptions from another arena

### Requirement: Strategic choices are inspectable
The AI SHALL evaluate candidate intents for receiving, intercepting, returning, recovering, waiting, and using movement resources, then expose the selected intent, candidate scores, and a concise reason.

#### Scenario: Choose an action
- **WHEN** multiple strategic intents are eligible
- **THEN** the AI selects the highest-ranked eligible intent and reports its score and reason

#### Scenario: No safe contact action is eligible
- **WHEN** the AI cannot safely attempt a balloon contact
- **THEN** it chooses a recovery or wait intent rather than forcing a contact

### Requirement: Difficulty and play style affect policy decisions
The AI SHALL provide easy, normal, hard, and expert difficulty and defensive, balanced, aggressive, and adaptive styles without changing player or balloon physics to favor the AI.

#### Scenario: Select a difficulty or style
- **WHEN** a player configures the AI difficulty or style
- **THEN** policy anticipation, risk preference, or candidate prioritization changes while the shared physics and match rules remain unchanged

#### Scenario: Adaptive style has insufficient history
- **WHEN** adaptive style has not observed enough of the current opponent's behavior
- **THEN** it uses the configured balanced baseline rather than claiming an unsupported prediction

### Requirement: AI respects authoritative turn and contact rules
The AI SHALL use match authority to avoid deliberately attempting a balloon contact when Player 2 is not eligible, while leaving contact validation, faults, turns, serves, scoring, and sets to the existing game systems.

#### Scenario: Opponent has the balloon turn
- **WHEN** Player 1 is the expected toucher during an active rally
- **THEN** the AI does not deliberately move into a balloon-contact action and may recover or wait

#### Scenario: Player 2 is the expected toucher
- **WHEN** Player 2 is expected to touch and the match accepts input
- **THEN** the AI may position for a legal contact but cannot override contact eligibility or its result

#### Scenario: A physical out-of-turn contact occurs
- **WHEN** an unintended collision produces an out-of-turn contact
- **THEN** the existing match rules resolve the fault without AI suppression or score modification

### Requirement: Opponent adaptation is bounded and match-local
The AI SHALL derive opponent tendencies only from behavior observed in the current match, retain bounded statistics across its points and sets, and clear them when that match ends.

#### Scenario: Observe repeated opponent behavior
- **WHEN** the opponent exhibits repeated movement, positioning, jump, or dash patterns
- **THEN** the AI may adjust its strategy using those observed patterns and expose the adjustment as an estimate

#### Scenario: Start or end a match
- **WHEN** a new match begins or the active match ends
- **THEN** prior-match tendency memory is cleared and no personal data is retained
