# Spec Delta

## MODIFIED Requirements

### Requirement: Ground-contact scoring
When the balloon reaches the scoring ground during an active round, the game SHALL award exactly one point to the last valid player to touch the balloon; if there was no valid touch, it SHALL award the point to the opponent of the round's opening server.

#### Scenario: Ground contact produces a point
- **WHEN** the balloon touches the scoring ground after Player 1 was the last valid toucher
- **THEN** Player 1 receives exactly one point

#### Scenario: No player touched the balloon
- **WHEN** the balloon touches the scoring ground and neither player made a valid touch during the round
- **THEN** the opponent of the opening server receives exactly one point

#### Scenario: Duplicate ground notifications
- **WHEN** additional ground contacts are reported while the same round is resolving
- **THEN** they do not award additional points

### Requirement: Downward-hit faults require timely ground contact
A downward-directed balloon contact SHALL remain pending until the balloon reaches the scoring ground or the 1.5-second confirmation window expires; a consecutive downward fault by the same player SHALL deduct one point, without reducing that player's score below zero, and give the next serve to the opponent.

#### Scenario: Downward hit reaches the floor in time
- **WHEN** a downward-directed hit is followed by scoring-ground contact within 1.5 seconds and the opponent has not made a valid contact, with no preceding consecutive downward fault by that player
- **THEN** the downward fault is confirmed, the round is replayed without a point deduction, and the same server serves again

#### Scenario: Same player repeats a downward fault consecutively
- **WHEN** the same player commits another downward-directed hit that reaches the scoring ground within 1.5 seconds during the consecutive-fault sequence
- **THEN** the downward fault is confirmed once, one point is deducted from that player without taking the score below zero, and the opponent serves next

#### Scenario: Opponent touches before the floor
- **WHEN** the opponent makes a valid balloon contact before the pending downward-hit fault reaches the floor
- **THEN** the pending fault is canceled, the contact is handled under normal turn rules, and play continues without a downward fault

#### Scenario: Confirmation window expires
- **WHEN** 1.5 seconds pass after a downward-directed hit without scoring-ground contact
- **THEN** the pending fault is cleared and play continues normally

#### Scenario: Expired downward hit later reaches the floor
- **WHEN** the balloon reaches the scoring ground after its downward-fault window has expired
- **THEN** the game applies ordinary ground-contact scoring and does not restore the expired downward fault
