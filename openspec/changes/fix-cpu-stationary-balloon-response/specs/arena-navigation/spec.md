# Spec Delta

## Purpose

Defines geometry-derived, physically executable navigation routes across arena floors, platforms, and climbable boundary walls.

## ADDED Requirements

### Requirement: Navigation nodes reflect traversable geometry
For each playable arena, navigation nodes SHALL be generated from collision geometry and player clearance rather than manually placed coordinates.

#### Scenario: Generate support and wall nodes
- **WHEN** a navigation graph is generated for an arena
- **THEN** its nodes represent clear player positions on support surfaces and reachable wall-contact positions, including valid left and right arena-boundary walls

#### Scenario: Reject obstructed node candidates
- **WHEN** a candidate node overlaps a solid surface or lies outside the player-accessible arena bounds
- **THEN** that candidate is omitted from the graph

### Requirement: Navigation edges represent verified actions
Every directed navigation edge SHALL identify a movement type and SHALL exist only when the current player physics can execute that action from its source node to its destination node.

#### Scenario: Classify available transitions
- **WHEN** a physical movement probe confirms a route between two nodes
- **THEN** the edge identifies walking, jumping, falling, dropping through a one-way platform, dashing, wall-jumping, or wall-climbing as applicable

#### Scenario: Reject wall-crossing transitions
- **WHEN** a candidate movement collides with a wall or fails to reach its destination under current movement physics
- **THEN** no executable edge is added for that movement

#### Scenario: Drop through a one-way platform
- **WHEN** the player can descend from a one-way platform using down plus jump
- **THEN** the graph includes a directed drop-through edge to the physically reached lower surface

#### Scenario: Traverse a boundary wall
- **WHEN** a boundary wall permits climbing or jumping away under current player movement rules
- **THEN** its wall nodes connect to the physically reachable wall or support nodes using the corresponding verified edge types

#### Scenario: Execute a wall-climbing edge
- **WHEN** the CPU follows a validated wall-climbing edge during its turn
- **THEN** it holds grab and up until it reaches the next wall node using the current movement physics

### Requirement: Navigation diagnostics identify inaccessible nodes
Validation of each arena graph SHALL report isolated nodes and nodes or connected regions unreachable from valid starting areas.

#### Scenario: Report isolated or unreachable nodes
- **WHEN** graph validation finds nodes without usable connections or routes from valid start regions
- **THEN** the report identifies their node IDs and unreachable components for review
