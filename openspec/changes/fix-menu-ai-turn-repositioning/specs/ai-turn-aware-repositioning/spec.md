# Spec Delta

## Purpose

Define una CPU que interpreta el turno autoritativo del globo correctamente y
se reposiciona de forma útil y legal mientras espera el turno del rival.

## ADDED Requirements

### Requirement: CPU contact eligibility follows the authoritative turn
The CPU SHALL treat the authoritative expected-balloon player as the sole source of contact-turn eligibility.

#### Scenario: CPU owns the turn
- **WHEN** the authoritative expected player is the CPU-controlled player
- **THEN** the CPU may evaluate reachable contact and recovery actions

#### Scenario: Rival owns the turn
- **WHEN** the authoritative expected player is the rival
- **THEN** the CPU SHALL not choose a deliberate balloon-contact action

#### Scenario: Turn changes after a valid contact
- **WHEN** the match accepts a valid balloon contact and changes the expected player
- **THEN** the CPU discards its incompatible intent and evaluates the new turn on its next decision

### Requirement: CPU repositions purposefully outside its turn
The CPU SHALL continue to move toward a reachable future recovery position while the rival owns the balloon turn.

#### Scenario: Projected balloon path offers a reachable recovery position
- **WHEN** the rival owns the turn and a projected balloon position can be reached through a valid route
- **THEN** the CPU chooses movement toward that recovery position while avoiding deliberate contact intent

#### Scenario: Ballon or rival is far from the CPU
- **WHEN** the rival owns the turn and the CPU is far from a likely future recovery area
- **THEN** the CPU keeps repositioning through reachable routes instead of waiting at an unrelated edge

#### Scenario: No reliable recovery route exists
- **WHEN** no reachable future recovery position is available
- **THEN** the CPU chooses a safe non-contact recovery or wait action without inventing movement capabilities

### Requirement: Tactical repositioning preserves game authority
The CPU SHALL express out-of-turn repositioning through normal player input and SHALL NOT alter player physics, balloon state, turn state, faults, or scoring.

#### Scenario: Route passes near the rival or balloon
- **WHEN** repositioning movement passes near another player or the balloon
- **THEN** existing physics and match validation resolve collisions and contacts
