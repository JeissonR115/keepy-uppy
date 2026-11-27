# Tasks

## 1. Safe positioning during the opponent's turn

- [x] 1.1 Enforce the rival-turn contact gate for both regular LocalBrain and TestCPUBrain so normal and dash contacts cannot register or physically push the balloon out of turn; add and pass `godot --headless --path . --script res://tests/test_cpu_opponent_turn_positioning.gd`.
- [x] 1.2 Select reachable staging positions from the predicted balloon trace, enforce the existing contact safety envelope, retain safe evasion when no route is suitable, and document the policy in `docs/modules/player.md`; verify both graph-backed Test CPU and graphless local CPU cases with the focused positioning test.

## 2. Geometry-derived wall-jump navigation

- [x] 2.1 Add deterministic, clearance-checked wall-contact anchors and node-side metadata to the graph schema; extend generation tests across the arena catalog and document the new node type in `data/nav_graphs/README.md` using `godot --headless --path . --script res://tests/test_cpu_nav_graph_generation.gd`.
- [x] 2.2 Extend movement probes and route execution to confirm wall contact and execute directed WALL_JUMP edges from wall anchors; verify valid and blocked wall cases with `godot --headless --path . --script res://tests/test_cpu_nav_graph_edges.gd` and `godot --headless --path . --script res://tests/test_nav_graph_brain.gd`.
- [x] 2.3 Regenerate all catalog graph bundles, visualize wall nodes and routes in Test CPU mode, and verify schema loading and reachability with `godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd -- --write` followed by the same command without `--write`.

## 3. Consecutive downward-fault penalty

- [x] 3.1 Preserve the confirmed same-player fault streak through replay setup and its accepted serve, reset it on the specified ordinary-point, different-fault, and new-match outcomes, and update the scoring documentation without changing the 1.5-second window.
- [x] 3.2 Add an end-to-end replay test for the first fault, the same player's next fault after a valid serve, one-point deduction clamped at zero, opponent next serve, and streak-reset cases; run `godot --headless --path . --script res://tests/test_cpu_rule_compliance.gd`.

## 4. Integration verification

- [ ] 4.1 Run the CPU positioning, navigation, scoring, existing local two-player, and headless startup tests; verify no physics changes, all generated graphs load, and changed GDScript files stay below the project line limit.
