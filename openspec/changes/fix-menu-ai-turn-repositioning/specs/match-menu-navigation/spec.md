# Spec Delta

## Purpose

Permite volver desde una partida al menú de selección y comenzar otra partida
sin conservar una pausa, foco o selección que bloquee la interacción.

## ADDED Requirements

### Requirement: Match return restores selectable menu
The game SHALL restore an interactive mode-selection menu when the player returns from a paused or completed match.

#### Scenario: Return from an active match
- **WHEN** the player opens the player-count menu from a paused active match
- **THEN** the menu accepts mode selection and arena selection for a new match

#### Scenario: Return after match completion
- **WHEN** the player confirms or cancels the winner screen
- **THEN** the mode-selection menu is visible, focused, and accepts input

### Requirement: Starting a subsequent match clears prior menu state
The game SHALL start a selected subsequent match with fresh input and presentation state.

#### Scenario: Select another mode and arena
- **WHEN** the player selects a mode and arena after returning to the menu
- **THEN** the selected match starts unpaused with its correct input mode and no prior winner or pause overlay blocking it

#### Scenario: Repeated menu return
- **WHEN** the player returns to the selector and starts matches more than once in one application session
- **THEN** every selection remains available and starts the chosen match mode and arena
