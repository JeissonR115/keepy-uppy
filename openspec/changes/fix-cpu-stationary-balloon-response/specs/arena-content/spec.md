# Spec Delta

## Purpose

Keeps temporary test props out of playable arenas while allowing isolated tests to retain coverage of reusable surface interactions.

## ADDED Requirements

### Requirement: Playable arenas exclude test props
Every arena offered for a normal match or Test CPU mode SHALL be free of placed test trampolines, fan currents, and spike hazards.

#### Scenario: Load an arena for a match
- **WHEN** a player selects any arena from the playable catalog
- **THEN** its loaded geometry contains no test trampoline, fan-current, or spike-hazard objects

#### Scenario: Verify retained mechanics in tests
- **WHEN** an automated test needs to exercise a removed surface or hazard interaction
- **THEN** the test uses an isolated fixture rather than adding that test object to a playable arena
