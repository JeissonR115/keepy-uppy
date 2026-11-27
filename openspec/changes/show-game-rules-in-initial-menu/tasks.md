# Tasks

## 1. Initial-selector rules screen

- [x] 1.1 Add a `GAME RULES` option and scrollable rules panel to the initial selector, with working back/cancel navigation that preserves the selector and does not start a match. Add `tests/test_player_count_menu_rules.gd` to verify opening, returning, unchanged match/mode state, and the displayed last-valid-toucher and 1.5-second rules; update `tests/test_cpu_test_mode_menu.gd` for the additional option. Verify with `godot --headless --path . --script res://tests/test_player_count_menu_rules.gd` and `godot --headless --path . --script res://tests/test_cpu_test_mode_menu.gd`.
- [x] 1.2 Update `docs/modules/ui.md` to document access and navigation for the rules screen. Verify `docs/modules/match.md` still matches runtime scoring and the 1.5-second warning, and update it only if it does not; cross-check both documents against the `round-scoring` delta.

## 2. Regression verification

- [x] 2.1 Run the menu, scoring, and fault regressions and a headless startup to confirm the new screen does not alter match behavior: `godot --headless --path . --script res://tests/test_match_menu_audio.gd`, `godot --headless --path . --script res://tests/test_round_scoring.gd`, `godot --headless --path . --script res://tests/test_cpu_rule_compliance.gd`, and `godot --headless --path . --quit-after 3`. Confirm the menu copy and `round-scoring` delta both state that a valid ground-ending rally awards the point to the last valid toucher and that the downward-hit window is 1.5 seconds.
