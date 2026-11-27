# Spec Delta

## ADDED Requirements

### Requirement: Navigation graphs preserve collision symmetry
For arenas whose collision geometry is symmetric about the playable centerline, generated navigation graphs SHALL preserve that symmetry for nodes and physically executable movement edges.

#### Scenario: Mirror nodes across a symmetric arena
- **WHEN** nodes are generated for collision geometry with a mirrored counterpart
- **THEN** each support or wall-contact node has a counterpart at the reflected position with matching surface metadata, opposite wall side where applicable, or is a self-mirrored centerline node

#### Scenario: Mirror physically executable edges
- **WHEN** a movement edge and its reflected movement are both confirmed by the physics probes
- **THEN** the graph contains both edges with the same movement type and their measured costs

#### Scenario: Respect asymmetric collision geometry
- **WHEN** a surface has no reflected counterpart in the actual arena geometry
- **THEN** the graph represents the surface that exists and does not invent a mirrored node or edge

### Requirement: Internal wall nodes cover each traversable side
Navigation graphs SHALL include wall-contact nodes on each side of an internal climbable wall when player clearance and wall contact are physically available.

#### Scenario: Reach both sides of an internal wall
- **WHEN** an internal climbable wall has clear player-sized space on both faces
- **THEN** generated nodes represent wall contact on both faces and record the correct side for each

#### Scenario: Only one wall face is traversable
- **WHEN** an internal wall's opposite face is blocked, outside playable bounds, or cannot be contacted by the player
- **THEN** only the physically reachable wall-contact side is represented

#### Scenario: Navigate a playable boundary wall
- **WHEN** a climbable wall forms the arena boundary
- **THEN** wall-contact nodes are generated only on its in-bounds playable face
