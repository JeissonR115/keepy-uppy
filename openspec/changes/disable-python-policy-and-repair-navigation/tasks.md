# Tasks

## 1. Remove Python policy from playable flows

- [x] 1.1 Remove menu/match startup, reconnect, configuration, and HUD indicator paths for the Python policy; add a focused test proving normal CPU, Test CPU, and two-player menu flows never start or contact Python, and run it with `godot --headless --path . --script res://tests/test_python_policy_gameplay_disabled.gd`.
- [x] 1.2 Keep only headless bridge/training components that are still used, isolate them from playable scenes, and document their explicit developer-only launch; verify the documented headless bridge test still passes and search playable scene references for coordinator, launcher, and Python status UI.

## 2. Generate and physically validate arena graphs

- [x] 2.1 Implement deterministic node generation from real support surfaces and player clearance, with no hand-authored coordinates; add tests proving candidates are supported, clear of walls, and derived for all catalog arenas, then run `godot --headless --path . --script res://tests/test_cpu_nav_graph_generation.gd`.
- [x] 2.2 Extend isolated movement probes to validate directed walking, jump, dash, fall, down-plus-jump platform drop-through, and supported wall-jump transitions; test wall-blocked, unreachable, and one-way-platform cases with `godot --headless --path . --script res://tests/test_cpu_nav_graph_edges.gd`.
- [x] 2.3 Version the graph schema, validate edge types and physical feasibility, report isolated/unreachable components, and deterministically regenerate all four bundled graphs; document generation/validation commands and verify with `godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd`.

## 3. Keep CPU routing and rules safe

- [x] 3.1 Update route execution to consume typed directed edges and recover/report when progress stalls or a destination is unreachable; add a multi-level movement test and run `godot --headless --path . --script res://tests/test_cpu_nav_graph_movement.gd`.
- [x] 3.2 Extend GDScript balloon prediction to rebound from arena collision surfaces without changing live physics; add wall/platform trace tests that compare prediction with actual collision outcomes and run `godot --headless --path . --script res://tests/test_cpu_interception_surfaces.gd`.
- [ ] 3.3 Add CPU rule-compliance tests for out-of-turn contact, downward hits reaching the floor within 1.5 seconds, and the second consecutive same-player penalty; verify the existing 1.5-second replay and score deduction remain unchanged with `godot --headless --path . --script res://tests/test_cpu_rule_compliance.gd`.

## 4. Expose and visually verify graph diagnostics

- [ ] 4.1 Extend the Test CPU dashboard with per-arena node/edge totals, edge counts by type, and isolated/unreachable node IDs; add a UI test that confirms metrics refresh when the selected arena changes and run `godot --headless --path . --script res://tests/test_cpu_nav_dashboard.gd`.
- [ ] 4.2 Open the dashboard for `classic`, `primary-flat`, `hazard-arena`, and `sky-towers`; compare its counts and diagnostics with the generator report and visually verify no edge crosses a wall and each valid one-way drop is drawn through its platform. Record the four-arena review and update graph/dashboard documentation.

## 5. Integration verification

- [ ] 5.1 Run the existing Godot test scripts and `godot --headless --path . --quit-after 5`; verify local two-player controls, headless training isolation, and all four generated graphs remain functional.
- [ ] 5.2 Run `scripts/check_source_line_limits.sh` and `openspec validate disable-python-policy-and-repair-navigation --strict`; resolve any GDScript/scene line-limit or artifact validation failures.
