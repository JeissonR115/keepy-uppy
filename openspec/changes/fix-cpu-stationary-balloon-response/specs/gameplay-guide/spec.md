# Spec Delta

## Purpose

Lets players learn the current match rules and both players' actions and controls from the initial selector before starting a game.

## ADDED Requirements

### Requirement: The initial selector provides a how-to-play guide
The initial selector SHALL provide a `HOW TO PLAY` option that opens a readable, scrollable guide without starting a match or changing its selected mode.

#### Scenario: Open the guide
- **WHEN** a player selects `HOW TO PLAY` from the initial selector
- **THEN** the guide opens and the match state, player count, and CPU mode remain unchanged

#### Scenario: Return to the selector
- **WHEN** a player closes the guide using its back or cancel action
- **THEN** the initial selector returns with its previous selection intact

### Requirement: The guide explains current rules and player actions
The guide SHALL describe the current scoring and fault rules and explain both players' available movement actions and their configured keyboard bindings.

#### Scenario: Read scoring and fault rules
- **WHEN** a player reads the guide
- **THEN** it describes turn order, the current point outcome, the 1.5-second downward-hit window, and the implemented consecutive-fault penalty consistently with match behavior

#### Scenario: Read movement controls
- **WHEN** a player reads the controls section
- **THEN** it identifies each player's left/right movement, jump, dash, grab/climb, and down-plus-jump platform drop-through controls, including that balloon contact requires no separate hit button

#### Scenario: Reflect remapped keys
- **WHEN** a player changes keyboard bindings and opens or revisits the guide
- **THEN** the displayed keys match the active bindings for Player 1 and Player 2
