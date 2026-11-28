# Bundled navigation graphs

These schema version 4 graphs are generated from each arena's collision
geometry and the current `PlayerController` physics. `support` nodes come from
raycast-detected floors and platforms; `wall_contact` nodes come from vertical
collision faces and record `wall_side` as `left` or `right`. Both node kinds
pass player-shape clearance checks. Directed edges are included only after an
isolated physics probe reaches the target with the recorded action and measured
travel cost. Actions include verified wall climbing (`CLIMB`) between adjacent
wall-contact anchors. The loader remains compatible with version 2 support-only
graphs and version 3 wall-aware graphs while bundled data is regenerated.

Regenerate all four files after changing arena geometry or movement:

```sh
godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd -- --write
godot --headless --path . --script res://tests/test_cpu_nav_graph_validation.gd
```

The first command regenerates the data; the second quickly checks schema,
deterministic ordering, edge types, and reachability diagnostics. Isolated or
unreachable nodes are reported rather than silently removed. `primary-flat`
has no one-way platforms; the other arenas include tested
`DROP_THROUGH` transitions where their geometry permits them.

Generated nodes preserve mirrored support positions and opposite wall sides
where the real collision geometry provides the counterpart. Centerline nodes
are self-mirrored, and asymmetric or blocked surfaces retain only their real
nodes. The versioned bundles are: `primary-flat` 43 nodes/108 directed edges,
`classic` 72/245, `hazard-arena` 120/391, and `sky-towers` 120/391.
