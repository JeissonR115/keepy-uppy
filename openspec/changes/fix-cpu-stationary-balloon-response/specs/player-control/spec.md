# Spec Delta

## MODIFIED Requirements

### Requirement: Wall movement uses arena surfaces only
Players SHALL be able to wall-jump or climb only from valid arena wall surfaces, including the playable left and right boundary walls, not from another player, while player-to-player physical collisions remain enabled.

#### Scenario: Players collide without becoming wall surfaces
- **WHEN** one player contacts the other player while moving, jumping, or dashing
- **THEN** their physical collision is preserved, but the contact does not enable wall-jumping or climbing

#### Scenario: Player attempts to climb or wall-jump from opponent
- **WHEN** a player holds the climb input or requests a wall jump while only another player is beside them
- **THEN** no wall-climb or wall-jump action is triggered by that player contact

#### Scenario: Climb or jump from a side boundary
- **WHEN** a player reaches either vertical arena boundary and holds the climb input or requests a wall jump
- **THEN** the boundary supports the corresponding climb or wall-jump action using the current movement rules
