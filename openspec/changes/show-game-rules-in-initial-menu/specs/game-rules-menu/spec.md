# Spec Delta

## Purpose

Lets players review the game's current scoring and fault rules from the initial selector before choosing a play mode, without changing match state.

## ADDED Requirements

### Requirement: Rules are accessible from the initial selector
The initial selector SHALL provide a game-rules screen that players can open and leave without starting a match or changing the selected play mode.

#### Scenario: Open rules before selecting a mode
- **WHEN** a player opens the game-rules option from the initial selector
- **THEN** the rules are readable and no match starts or play mode is selected

#### Scenario: Return to the initial selector
- **WHEN** a player closes the rules screen using its back or cancel action
- **THEN** the initial selector returns with its existing play-mode options available

### Requirement: Displayed rules match current match behavior
The rules screen SHALL describe the current turn, ground-scoring, out-of-turn, and downward-hit outcomes without changing their gameplay behavior.

#### Scenario: Score after a valid rally
- **WHEN** the balloon reaches the scoring ground after a valid touch
- **THEN** the rules identify the last valid toucher as the point winner

#### Scenario: Score without a valid touch
- **WHEN** the balloon reaches the scoring ground without a valid touch in the round
- **THEN** the rules identify the opponent of the opening server as the point winner

#### Scenario: Out-of-turn touch
- **WHEN** a player touches the balloon outside their turn
- **THEN** the rules identify the opponent as the point winner

#### Scenario: Downward fault within the warning window
- **WHEN** a downward hit is followed by scoring-ground contact within 1.5 seconds
- **THEN** the rules explain that the first such fault replays without a point, and a consecutive fault by the same player deducts one point without reducing the score below zero and gives the next serve to the opponent

#### Scenario: Downward warning expires
- **WHEN** the balloon does not reach the scoring ground within 1.5 seconds after a downward hit
- **THEN** the rules explain that the warning expires and normal play continues
