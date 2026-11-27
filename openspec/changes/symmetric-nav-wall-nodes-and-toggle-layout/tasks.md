# Tasks

## 1. Symmetric, geometry-verified navigation

- [ ] 1.1 Audit the collision geometry of all four arenas and update geometry-derived node generation to include mirrored support candidates and wall-contact nodes on every physically traversable face; keep centerline nodes self-paired and do not invent nodes for asymmetric or blocked geometry. Add `tests/test_cpu_nav_graph_symmetry.gd` for reflected position/metadata checks, wall-side coverage, bounds, and real-geometry exceptions; verify with `godot --headless --path . --script res://tests/test_cpu_nav_graph_symmetry.gd` and `godot --headless --path . --script res://tests/test_cpu_nav_graph_generation.gd`.
- [ ] 1.2 Verify mirrored movement edges with the existing physical probes, regenerate all four bundled graph files, and update documented node/edge counts and symmetry diagnostics. Verify with `godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd -- --write`, then run `test_cpu_nav_graph_validation.gd`, `test_cpu_nav_graph_edges.gd`, `test_cpu_nav_graph_movement.gd`, and `test_cpu_nav_dashboard.gd`; update `docs/cpu-ai-bridge.md` and `data/nav_graphs/README.md`.

## 2. Right-aligned Test CPU visibility control

- [ ] 2.1 Anchor the HIDE/SHOW button to the viewport's upper-right edge without moving the options panel or changing toggle behavior. Extend `tests/test_cpu_test_controls.gd` to verify right-edge placement, visibility while the panel is hidden, and correct bounds at multiple viewport sizes; verify with `godot --headless --path . --script res://tests/test_cpu_test_controls.gd`.

## 3. Integration

- [ ] 3.1 Run the integration tests `test_cpu_nav_graph_symmetry.gd`, `test_cpu_nav_graph_validation.gd`, `test_cpu_nav_dashboard.gd`, and `test_cpu_test_controls.gd`; verify project startup and strict OpenSpec validation with `godot --headless --path . --quit-after 3` and `openspec validate symmetric-nav-wall-nodes-and-toggle-layout --strict`.
