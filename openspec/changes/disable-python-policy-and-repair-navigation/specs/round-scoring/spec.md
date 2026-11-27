# Spec Delta

## MODIFIED Requirements

### Requirement: Downward-hit faults require timely ground contact
A downward-directed balloon contact SHALL remain pending until the balloon reaches the scoring ground or the 1.5-second confirmation window expires.

#### Scenario: Downward hit reaches the floor in time
- **WHEN** a downward-directed hit is followed by scoring-ground contact within 1.5 seconds and the opponent has not made a valid contact
- **THEN** the downward fault is confirmed and the existing downward-fault replay or penalty resolution is applied exactly once

#### Scenario: Opponent touches before the floor
- **WHEN** the opponent makes a valid balloon contact before the pending downward-hit fault reaches the floor
- **THEN** the pending fault is canceled, the contact is handled under normal turn rules, and play continues without a downward fault

#### Scenario: Confirmation window expires
- **WHEN** 1.5 seconds pass after a downward-directed hit without scoring-ground contact
- **THEN** the pending fault is cleared and play continues normally

#### Scenario: Expired downward hit later reaches the floor
- **WHEN** the balloon reaches the scoring ground after its downward-fault window has expired
- **THEN** the game applies ordinary ground-contact scoring and does not restore the expired downward fault

#### Scenario: Same player repeats a downward-hit fault
- **WHEN** the same player commits a second consecutive downward-hit fault
- **THEN** that player's score is reduced by one point, not below zero, and the point is replayed with the opponent serving next
