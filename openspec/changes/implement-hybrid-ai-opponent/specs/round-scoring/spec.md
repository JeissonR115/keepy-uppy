# Spec Delta

## MODIFIED Requirements

### Requirement: Ground-contact scoring
For ordinary ground-contact point resolution, the game SHALL award exactly one point to the last valid toucher, or to the opponent of the opening server if no valid touch occurred. When a confirmed out-of-turn fault ends the round, the game SHALL award the point to the opponent of the faulting player. Downward-hit faults SHALL use their separate replay or penalty resolution.

#### Scenario: Ground contact produces a point
- **WHEN** the balloon touches the scoring ground after Player 1 was the last valid toucher and no fault is pending
- **THEN** Player 1 receives exactly one point

#### Scenario: No player touched the balloon
- **WHEN** the balloon touches the scoring ground and neither player made a valid touch during the round
- **THEN** the opponent of the opening server receives exactly one point

#### Scenario: Duplicate ground notifications
- **WHEN** additional ground contacts are reported while the same round is resolving
- **THEN** they do not award additional points

#### Scenario: Confirmed fault determines the point
- **WHEN** an out-of-turn fault is confirmed during the round
- **THEN** the opponent of the faulting player receives the point under the existing fault resolution

#### Scenario: Downward fault is confirmed
- **WHEN** a downward-hit fault is confirmed at scoring-ground contact
- **THEN** the existing replay or repeated-fault penalty is applied instead of ordinary last-toucher scoring

### Requirement: Downward-hit faults require timely ground contact
A downward-directed balloon contact SHALL remain pending until the balloon reaches the scoring ground or the configured confirmation window expires.

#### Scenario: Downward hit reaches the floor in time
- **WHEN** a downward-directed hit is followed by scoring-ground contact within the configured confirmation window and the opponent has not made a valid contact
- **THEN** the downward fault is confirmed and the existing downward-fault replay or penalty resolution is applied exactly once

#### Scenario: Opponent touches before the floor
- **WHEN** the opponent makes a valid balloon contact before the pending downward-hit fault reaches the floor
- **THEN** the pending fault is canceled, the contact is handled under normal turn rules, and play continues without a downward fault

#### Scenario: Confirmation window expires
- **WHEN** the configured confirmation window expires after a downward-directed hit without scoring-ground contact
- **THEN** the pending fault is cleared and play continues normally

#### Scenario: Expired downward hit later reaches the floor
- **WHEN** the balloon reaches the scoring ground after its downward-fault window has expired
- **THEN** the game applies ordinary ground-contact scoring and does not restore the expired downward fault
