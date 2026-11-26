# Spec Delta

## Purpose

Defines the supported local match mode after removing automated opponents and their supporting processes, while retaining simultaneous local play for two human players.

## ADDED Requirements

### Requirement: Offer only local two-player matches
The main menu SHALL offer matches for two human players and SHALL NOT offer a single-player opponent or CPU test mode.

#### Scenario: Choose a match mode
- **WHEN** the player opens the main menu
- **THEN** a two-player local match is the only selectable match mode, alongside non-match settings

#### Scenario: Control both players
- **WHEN** a local match is played
- **THEN** Player 1 and Player 2 respond independently to their configured local input actions and retain the normal gameplay rules

### Requirement: Run without AI services
Starting and playing a normal match SHALL NOT require or start an AI process, external Python project, network listener, or AI bridge.

#### Scenario: Start a local match without external tools
- **WHEN** the game is opened and a two-player match is started without Python or AI configuration
- **THEN** the match starts and runs using only the local game project
