# Tasks

## 1. Return safely to match selection

- [x] 1.1 Audit the pause, winner, and player-count menu transition states; add an explicit return-to-selection action that ends or abandons the active match cleanly before a new mode is selected, and verify a paused local match can return to the selectable main menu. The explicit `RETURN TO MENU` pause action abandons active match state, disables the AI controller, and opens the selector. `test_match_menu_return.gd` and `test_pause_menu.gd` passed.
- [x] 1.2 Reset pause panels, winner overlay, keyboard navigation, focus, audio state, and input sources on menu return and new-match launch; extend the menu scene test to start local and AI matches consecutively in one scene and verify the chosen arena/mode launches unpaused. `test_match_menu_return.gd` now verifies pause/winner overlays, selector focus, menu/match music, keyboard/command sources, and local → AI → local launches in one scene; it passes.
- [x] 1.3 Preserve restart-in-place as a distinct pause action, update visible menu copy if needed, and verify restarting keeps the current mode while returning to selection permits changing it. `test_match_menu_return.gd` confirms restart resets match state without leaving local or AI mode, while the separate return action permits local → AI → local selection; it passes.

## 2. Correct turn-aware CPU decisions

- [x] 2.1 Trace the authoritative expected-player value from `MatchManager` through `AIObservation`, `AIController`, and `AIUtilityEvaluator`; correct any identity inversion and add utility tests for both P1-turn and P2-turn contact eligibility. `MatchManager.expected_balloon_player` is mapped to a stable player ID; the playable controller captures P2, and the evaluator permits contacts only when that ID matches the expected player. Existing observation and utility tests verify stable identities, eligible P2 turn, and blocked P1 turn; both passed with Godot 4.7.2.
- [x] 2.2 Clear stale contact intent and one-shot command edges when an accepted contact changes the expected player; verify the controller follows the new turn without modifying match, balloon, or player physics state. `AIController` now resets its submitted command and transient decision/navigation state on `balloon_turn_changed`; `test_ai_turn_transition.gd` exercises an accepted MatchManager contact, confirms player physics is unchanged by the reset, and verifies the next observation/filter follows the new turn.
- [x] 2.3 Keep the action/data/architecture documentation aligned with the authoritative-turn source and verify the documented focused AI test commands run successfully. Updated `AI_ACTION_SPECIFICATION.md`, `AI_DATA_DICTIONARY.md`, and `AI_INTEGRATION_ARCHITECTURE.md` to document `MatchManager.expected_balloon_player` as sole turn authority and describe clearing AI command/route state on `balloon_turn_changed`. `test_ai_observation.gd`, `test_ai_utility_evaluator.gd`, and `test_ai_turn_transition.gd` passed on Godot 4.7.2; Godot emitted only ObjectDB/resource cleanup warnings on exit.

## 3. Make off-turn recovery purposeful

- [x] 3.1 Refine future-recovery target scoring to select a reachable route toward likely balloon recovery zones, using rival position and bounded observations only as costs; verify distant balloon/rival cases produce directional non-contact movement. `_select_future_recovery()` now adds the support point's estimated distance from each predicted balloon sample, normalized by the existing arena-adjusted run-speed constant, to route/anticipation costs; rival distance and bounded adaptive tendencies remain cost-only. `test_ai_utility_evaluator.gd` verifies directional movement to a distant future zone, contact actions remain ineligible, and a reachable elevated support target is preferred when closer to the predicted path. The focused utility test passed.
- [x] 3.2 Retain safe fallback behavior for uncertain trajectories, unavailable routes, stalled edges, and low resources; extend utility and route-progress tests to verify no deliberate out-of-turn contact or repeated ineffective command loop occurs. Utility tests confirm uncertain/unavailable navigation falls back to neutral recovery, low dash resources do not emit a dash command, and all out-of-turn contact candidates remain ineligible. `test_ai_navigation_progress.gd` now confirms a stalled edge is passed to the planner as invalid and an alternate route is selected. Utility, route-progress, and navigation-planner tests passed.
- [ ] 3.3 Run controller-backed scene tests for walking, jump, climb, drop, and dash alongside off-turn repositioning, and verify `MatchManager` remains authoritative for contacts, faults, turns, and scoring.

## 4. Integration verification

- [ ] 4.1 Run the menu, AI utility, navigation, turn/contact, scoring, and seeded tactical-match suites; record results and distinguish pre-existing engine cleanup/log warnings from assertion failures.
- [ ] 4.2 Run `openspec validate fix-menu-ai-turn-repositioning --json` and update this checklist with the completed verification evidence.

## Workflow follow-up

- Archive the change after implementation and review are complete.
