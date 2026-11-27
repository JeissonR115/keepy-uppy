# Spec Delta

## MODIFIED Requirements

### Requirement: Downward-hit faults require timely ground contact
A downward-directed balloon contact SHALL remain pending until the balloon reaches the scoring ground or the 1.5-second confirmation window expires. A second consecutive downward-hit fault by the same player SHALL deduct one point, not below zero, and give the opponent the next serve.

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

#### Scenario: First downward fault by a player
- **WHEN** a player commits a downward-hit fault and that player has not committed the immediately preceding downward-hit fault
- **THEN** the point is replayed without deducting a point, and the faulting player remains the server for the replay

#### Scenario: Same player repeats the downward fault
- **WHEN** the same player commits a second consecutive downward-hit fault after the replay's required valid serve/contact
- **THEN** one point is deducted from that player's score without reducing it below zero, and the opponent serves the replay

#### Scenario: Downward-fault streak ends
- **WHEN** an ordinary point is completed, a different player commits the next downward-hit fault, or a new match begins
- **THEN** the prior player's consecutive downward-fault streak no longer contributes to a later penalty
