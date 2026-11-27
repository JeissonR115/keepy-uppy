# Spec Delta

## Purpose

Defines an optional offline workflow for generating reproducible match episodes, training and evaluating learned components, and using a verified local model without making learning a gameplay startup dependency.

## ADDED Requirements

### Requirement: Training episodes are reproducible
The training workflow SHALL reset complete matches to known states, record gameplay randomness and configuration, and terminate episodes from authoritative match outcomes.

#### Scenario: Repeat an episode
- **WHEN** an episode is run again with the same seed, arena, policy versions, and configuration
- **THEN** it starts from the same declared initial conditions and records comparable authoritative outcomes

#### Scenario: Match reaches an authoritative terminal state
- **WHEN** the match reaches `MatchManager.MatchState.COMPLETE`
- **THEN** the harness records the authoritative result and resets all episode-local policy state before the next episode

#### Scenario: Episode is stopped before match completion
- **WHEN** an episode is stopped without an authoritative completed match
- **THEN** the harness marks it incomplete, does not invent a winner, and excludes it from valid-match export

### Requirement: Reference-opponent episodes are reproducible and policy-labeled
The offline harness SHALL provide deterministic defensive, aggressive, balanced, and seeded-variable reference profiles, allow the reference policy to control either player, and record the commands and observations for both sides through the existing input and match-authority paths. These scripted profiles SHALL be identified as reference heuristics, not trained models.

#### Scenario: Select a reference profile and side
- **WHEN** an offline episode is configured with a profile, seed, and controlled player ID
- **THEN** the harness uses an explicit offline-episode match mode, the selected profile issues commands through that player's existing input source, and all actions respect the authoritative turn, match state, and shared movement controller

#### Scenario: Repeat a variable-profile episode
- **WHEN** the same seed, arena, side, and profile configuration is run again
- **THEN** profile selection and resulting policy decisions are reproducible

#### Scenario: Record a complete episode
- **WHEN** the authoritative match reaches its terminal state
- **THEN** the record includes the configured and active profiles, seed, initial observation, both sides' observation/command decisions, duration, finish reason, and authoritative result

#### Scenario: Episode is incomplete or invalid
- **WHEN** setup, decision capture, validation, or match completion fails
- **THEN** the run is marked incomplete or discarded and is not exported or counted as a valid complete match

#### Scenario: Export a reference episode
- **WHEN** an episode is exported
- **THEN** its schema, observations, command bounds, profile labels, terminal result, and valid completion status are checked before bounded local JSONL export

### Requirement: Training records are versioned and local
The training workflow SHALL store only bounded, versioned observations, commands, configuration, and authoritative outcomes locally, without personal data or network transfer.

#### Scenario: Record a decision
- **WHEN** an episode decision is recorded
- **THEN** the record identifies its schema, seed, match, arena, observation, command, and subsequent authoritative result

#### Scenario: Invalid or incompatible record
- **WHEN** a record has an unsupported schema or invalid field
- **THEN** the workflow rejects it with a visible error instead of silently coercing it

### Requirement: Learned behavior is distinguishable from heuristics
The system SHALL identify a policy as learned only when an actual trained artifact is loaded, and SHALL report its version and runtime status separately from heuristic decisions.

#### Scenario: Heuristic policy is active
- **WHEN** no trained artifact is selected
- **THEN** the system reports that it is using the deterministic utility policy and makes no claim that it learned

#### Scenario: Trained artifact is active
- **WHEN** a compatible trained artifact is explicitly selected and loaded
- **THEN** the system reports its identity and inference status separately from utility-policy scores

### Requirement: Learning methods are evaluated against the utility baseline
The offline workflow SHALL evaluate supervised prediction first and consider reinforcement learning only after identifying a measured limitation in the utility baseline and meeting episode, reset, and legality prerequisites.

#### Scenario: Compare a learned candidate
- **WHEN** a candidate model is evaluated
- **THEN** it is compared with the deterministic utility baseline on held-out matches or seeds using match outcomes, faults, valid returns, and decision cost

#### Scenario: Candidate does not improve held-out play
- **WHEN** a candidate fails to improve the declared held-out measures or increases invalid actions
- **THEN** it is not promoted as the active policy

### Requirement: Reference heuristic profiles are evaluated with a balanced offline benchmark
The offline workflow SHALL support objective comparison of the defensive, aggressive, balanced, and variable reference profiles across all ordered profile pairings, self-play, mirrored player sides, registered arenas, and reproducible seed blocks before using those results to justify ML or RL.

#### Scenario: Run a profile comparison cell
- **WHEN** a benchmark is configured with a seed split, profile matrix, arena set, and common match settings
- **THEN** every cell uses the same declared conditions, both player-side assignments are covered for distinct profiles, and self-play is reported as seat-balance data rather than relative profile superiority

#### Scenario: Keep development and held-out seeds separate
- **WHEN** a benchmark is run with a selected seed split
- **THEN** development and held-out seeds come from disjoint versioned pools, the split is recorded in the report, and held-out results are not included in development aggregation

#### Scenario: Aggregate authoritative match outcomes
- **WHEN** a complete benchmark episode is summarized
- **THEN** point, fault, downward-penalty, set, duration, side, arena, and match-win metrics come only from validated episode records and authoritative `MatchManager` signals

#### Scenario: Sample is too small or incomplete
- **WHEN** a comparison has fewer than the configured minimum of complete paired seed blocks or contains incomplete/corrupt records
- **THEN** incomplete records are excluded from valid denominators, comparisons below 30 complete paired seeds or below 25% representation for either opening server are labeled inconclusive, and no superior profile is declared

#### Scenario: Interpret a strategic weakness
- **WHEN** a benchmark reports an unfavorable result or action-use pattern
- **THEN** it is labeled as an observed signal; causal explanations such as poor anticipation remain hypotheses until supported by recorded decisions and repeated held-out results

### Requirement: Model inference is optional, local, and verified
A trained model SHALL run only through an explicitly selected local inference path whose format, runtime, Godot compatibility, and target-platform behavior have been verified; training or model loading SHALL NOT be required for local two-player play.

#### Scenario: Start without a model runtime
- **WHEN** the user starts local two-player mode or heuristic AI without a trained runtime installed
- **THEN** the game remains available without downloading or contacting a service

#### Scenario: Select a model with incompatible runtime
- **WHEN** a selected model or inference runtime fails compatibility or loading checks
- **THEN** the user receives a visible recoverable error and no invalid action is executed

#### Scenario: Run trained inference offline
- **WHEN** a verified model is selected on a supported platform with no Internet connection
- **THEN** inference uses only local resources and does not contact an external service
