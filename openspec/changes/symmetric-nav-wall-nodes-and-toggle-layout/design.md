# Design

## Context

See `proposal.md` for motivation and the spec deltas for observable requirements. Navigation candidates are sampled from arena collision geometry, clearance-checked, and movement edges are verified by isolated physics probes. The wall scan currently traverses each sample line in one direction, with a special reverse query only at the left boundary. In the bundled graphs, `classic` has 22 `left` versus 13 `right` wall-contact nodes; `sky-towers` and `hazard-arena` have 40 versus 20. `hazard-arena` instantiates the `sky-towers` geometry. The visibility button is currently positioned at `(4, 4)` in the upper-left corner.

The graph schema already stores node kind and wall side, so this change need not alter the schema. Arena bounds determine the horizontal reflection axis; actual collision geometry, not arena names or preview images, determines whether a counterpart should exist.

## Goals / Non-Goals

**Goals:**
- Make generated node and edge coverage mirror the actual collision geometry in arenas that are geometrically symmetric.
- Represent each physically accessible face of an internal climbable wall, without placing nodes outside playable bounds.
- Keep graph data deterministic and movement edges physically verified.
- Keep the HIDE/SHOW button visible and accessible at the viewport's upper-right edge.

**Non-Goals:**
- Changing arena collision geometry, player physics, scoring, or graph schema.
- Forcing symmetric output for surfaces that are not symmetric in the actual collision geometry.
- Moving the debug options panel or changing its controls and visibility behavior.

## Decisions

1. **Treat symmetry as a geometry property, not an arena-wide assumption.** Use the center of each arena's playable bounds as the candidate reflection axis. Compare detected support and wall surfaces, including one-way metadata, before requiring mirrored nodes. A centerline node is its own counterpart. If the geometry has no reflected surface, retain the real node and do not synthesize one.

2. **Sample wall faces from both directions and validate each contact.** Cast each wall-height sample in both horizontal directions so an internal wall's opposite face can be discovered. Convert each surface normal to the corresponding player contact position and side, then keep the candidate only when player-shape clearance and the existing wall-contact probe succeed. Deduplicate by position, kind, and wall side. Arena boundaries naturally retain only their in-bounds face because the other candidate fails playable-bounds and clearance checks.

3. **Keep edge symmetry evidence-based.** Generate candidate transitions between the corrected nodes using the existing movement classifier. Probe each direction with real player physics; retain a mirrored edge pair only when both probes reach their destinations. Compare edge action types and probe-derived costs in tests rather than copying one edge to fabricate its counterpart. Regenerate the four bundled JSON graphs deterministically without changing schema version 4.

4. **Anchor only the visibility button to the viewport.** Use a top-right Control anchor with a small right and top inset instead of a fixed left-side position. Leave the options panel at its current upper-left location and keep the button outside that panel's visibility toggling.

5. **Test geometry symmetry separately from generated graph symmetry.** Add assertions for paired support nodes, opposite-side wall contacts, self-paired centerline nodes, and mirrored transitions in geometrically symmetric fixtures/arenas. For asymmetric geometry, verify that its unpaired nodes match real surfaces. Extend the Test CPU controls test to check the button's viewport bounds and right-side alignment after resize, as well as hide/show availability and unchanged simulation state.

## Risks / Trade-offs

- **Reverse wall scans can discover duplicate or incorrectly oriented contacts** → Normalize side metadata from the actual contact direction, deduplicate deterministically, and require the existing clearance/contact checks.
- **A visual impression of symmetry may not match collision data** → Test the collision geometry itself; report asymmetry rather than adding unreachable nodes or changing arena physics.
- **New counterpart nodes change node IDs and bundled edge lists** → Regenerate all four graph files and validate schema, reachability, movement probes, and deterministic ordering before updating the documented counts.
- **Viewport scaling may expose a hard-coded offset or clipping** → Use Control anchors and verify bounds at multiple viewport sizes; keep the button's footprint inside the visible rectangle.

## Migration Plan

Regenerate all bundled navigation JSON files with the existing graph-generation validation script after the generator changes. Validate each graph against its arena and run movement, symmetry, wall-contact, dashboard, and Test CPU control tests. No graph-format migration is required. Rollback consists of reverting the generator/panel changes and the regenerated JSON files.

## Open Questions

None. The design assumes arena collision geometry remains unchanged; if the audit finds a mismatch between intended and actual geometry, implementation should report it rather than silently editing the level.
