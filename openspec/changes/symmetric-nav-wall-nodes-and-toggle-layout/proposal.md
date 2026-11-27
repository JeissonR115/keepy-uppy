# Proposal

## Why

Navigation graphs for arenas with mirrored collision geometry should provide matching routes on both halves, but current bundles contain unmatched wall-contact nodes and uneven wall-side counts. The Test CPU `HIDE/SHOW` control is also fixed to the upper-left corner instead of the right side of the screen.

## What Changes

- Audit each arena's collision geometry and symmetry before comparing generated navigation nodes.
- Generate physically valid mirror counterparts for support and wall-contact nodes wherever collision geometry is symmetric. Internal walls receive nodes on each side only when the player has clearance and can make wall contact; arena boundary walls receive nodes only on the playable side.
- Validate mirrored edge coverage through the existing movement probes; do not fabricate nodes or edges where the actual geometry or physics prevents them.
- Move the Test CPU visibility button to the viewport's upper-right side while keeping it available when the options panel is hidden.
- Add regression coverage for symmetric nodes and edges, two-sided wall contacts, and toggle placement and behavior at different viewport sizes.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `cpu-ai-bridge`: require generated navigation graphs to reflect symmetric collision geometry and include physically reachable wall-contact positions on both traversable sides of internal walls.
- `cpu-test-debug-ui`: require the panel visibility control to remain available at the right side of the viewport.

## Impact

- Navigation generation and validation: `src/managers/cpu_nav_graph_node_generator.gd`, `src/managers/cpu_nav_graph_generator.gd`, navigation graph tests, and `data/nav_graphs/*.json`.
- Test CPU panel layout: `src/scenes/ui/debug/cpu_debug_panel.gd` and `tests/test_cpu_test_controls.gd`.
- No arena collision geometry, player physics, scoring rules, external interfaces, or dependencies are intended to change. If an arena's collision geometry is not actually symmetric, its graph will continue to represent that geometry rather than adding synthetic mirrored routes.
