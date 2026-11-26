# Keepy Uppy AI Integration Audit

**Audit date:** 2026-11-25  
**Scope:** read-only architecture audit for a future local Player 2 opponent. No AI is implemented by this document.

## Evidence labels

- **Current:** verified in a source file, scene, or project setting in this workspace.
- **Derived:** computed from current values or behavior; not an existing project field.
- **Proposed:** a future integration decision, not an implemented feature.
- **Historical / unverified:** appears in old documentation or prior test results and must not be presented as a current guarantee.

## Project and startup

- **Current:** `project.godot` targets Godot 4.7 (`config/features`) and starts `src/scenes/main/main.tscn`. The installed executable used for this audit reports Godot 4.7.2.
- **Current:** the only project autoload is `AudioManager`.
- **Current:** the main scene contains `ControlSettingsManager`, `Arena`, `PlayerCountMenu`, and `MainMatchPresentation`. The arena scene has `start_match_on_ready = false`; choosing an arena from the menu calls `MatchManager.restart_match()`.
- **Current:** the game menu's playable option is `2 PLAYERS`; it starts local two-player play. Existing local behavior must remain the default if an AI mode is later added.

See [`project.godot`](project.godot), [`main.tscn`](src/scenes/main/main.tscn), [`arena.tscn`](src/scenes/levels/arena.tscn), and [`player_count_menu.gd`](src/scenes/ui/menus/player_count_menu.gd).

## Scene and ownership map

```text
Main
├── ControlSettingsManager
├── Arena
│   ├── MapRoot
│   ├── Camera2D
│   ├── Player1
│   ├── Player2
│   ├── Balloon
│   ├── MatchManager
│   ├── Scoreboard
│   └── LevelManager
├── PlayerCountMenu
└── MainMatchPresentation
```

- **Current:** `Player1` and `Player2` are instances of the same `player_placeholder.tscn`, with the shared `PlayerController`. P2 sets `input_prefix = "player_2"` and selects its own visual profile.
- **Current:** `PlayerController` owns the player physics loop and the `move_and_slide()` call. Movement, jump, dash, climbing, surface behavior, collisions, and presentation are shared by both players.
- **Current:** `BalloonController` owns the balloon's `RigidBody2D` state, contact areas, impulse calculations, and queued contact data.
- **Current:** `MatchManager` is the authoritative owner of match state, serve, expected toucher, turn validation, faults, points, sets, and match completion. `Scoreboard` listens to its signals and presents state; it does not own match rules.
- **Current:** `LevelManager` selects `ArenaData`, loads its map scene, and applies bounds, spawn positions, and player/balloon multipliers. Map geometry is separate from the persistent players, balloon, and managers.

See [`player_placeholder.tscn`](src/models/player/player_placeholder.tscn), [`player_controller.gd`](src/models/player/player_controller.gd), [`balloon_controller.gd`](src/models/balloon/balloon_controller.gd), [`match_manager.gd`](src/managers/match_manager.gd), [`level_manager.gd`](src/managers/level_manager.gd), and [`arena_data.gd`](src/resources/arena_data.gd).

## Player input and movement

- **Current:** `PlayerInputReader` reads global Input Map actions directly. `PlayerActionCatalog` defines seven actions per player: left, right, up, down, jump, dash, and grab.
- **Current:** defaults are A/D/W/S, F, G, R for P1 and arrow keys, 1, 2, 4 for P2 (jump, dash, grab respectively). `ControlSettingsManager` permits keyboard rebinding and persists it in `user://controls.cfg`.
- **Current:** the controller reads continuous horizontal/vertical intent, jump held/just-pressed state, dash just-pressed state, and grab held state. A future source must preserve those hold and edge semantics.
- **Current:** `MovementState` contains `NORMAL`, `DASH`, and `CLIMB`. Exposed controller state includes `facing_direction`, `is_dashing`, `dash_direction`, `dash_available`, dash/coyote/jump timers, `climb_stamina`, and `arena_speed_multiplier`. `global_position`, `velocity`, and floor/collision queries come from `CharacterBody2D`.
- **Current:** movement tuning is centralized in `player_movement_constants.gd`; examples include `MAX_RUN = 130`, `GRAVITY = 1100`, `JUMP_SPEED = -250`, `DASH_SPEED = 300`, and `DASH_TIME = 0.2`.
- **Current:** collision behavior includes solid arena geometry, one-way platforms, trampolines, and explicitly grouped climbable walls. A dash can cause a balloon rescue and has separate afterimage behavior.
- **Not present:** there is no command-source interface or AI-specific player input API. `PlayerController` is not currently injectable with a non-keyboard source.

See [`player_input_reader.gd`](src/models/player/player_input_reader.gd), [`player_action_catalog.gd`](src/models/player/player_action_catalog.gd), [`player_movement_constants.gd`](src/models/player/player_movement_constants.gd), [`player_dash_techniques.gd`](src/models/player/player_dash_techniques.gd), [`player_climb_techniques.gd`](src/models/player/player_climb_techniques.gd), [`player_surface_techniques.gd`](src/models/player/player_surface_techniques.gd), and [`control_settings_manager.gd`](src/managers/control_settings_manager.gd).

## Balloon, turn, and scoring flow

- **Current:** `BalloonController` exposes `player_hit`, `dash_rescued`, `contact_visualized`, `ground_touched`, and `spikes_touched`. A contact queues an impulse; `MatchManager.resolve_pending_contacts()` checks the expected player before asking the balloon to apply it.
- **Current:** `expected_balloon_player` is the authoritative touch turn. `priority_player` controls player-to-player push strength; it does not decide the balloon turn.
- **Current:** `MatchManager` has `SETTING_UP`, `ACTIVE`, `ROUND_OVER`, and `COMPLETE` states, an `accepting_gameplay_input` gate, per-player scores and sets, `round_server`, `next_server`, `last_valid_toucher`, and `round_has_valid_contact`.
- **Current:** match signals include `coin_toss_completed`, `round_started`, `balloon_turn_changed`, `score_changed`, `set_score_changed`, `round_ended`, `set_won`, `set_ended`, `downward_fault_replayed`, and `match_ended`.
- **Current:** the configured defaults are target score 5, three sets to win, and a 1.5-second round intermission. Only the match manager awards points/sets or resolves faults.
- **Current:** contact legality is split across balloon contact arming, setup-overlap/cooldown checks, and match turn validation. No public `can_contact`/legal-action query currently exists.
- **Derived:** relative positions, distance, time-to-intercept, contact probability, projected balloon path, and whether a contact is likely to be legal would need to be calculated or exposed by a future API. No trajectory predictor or opponent-action memory exists in current runtime code.

See [`match_manager.gd`](src/managers/match_manager.gd), [`balloon_controller.gd`](src/models/balloon/balloon_controller.gd), [`scoreboard.gd`](src/scenes/ui/hud/scoreboard.gd), and [`arena_data.gd`](src/resources/arena_data.gd).

## AI, ML, and communication status

- **Current:** no AI controller/brain, observation builder, model, dataset, training harness, Python launcher, ONNX runtime, TCP/UDP/WebSocket endpoint, or AI-specific project setting is present in the executable project.
- **Current:** the current project configuration has no Python or ML dependency declaration. `src/`, `scripts/`, `tests/`, and `project.godot` contain no active bridge or socket integration.
- **Proposed:** keep initial inference in-process and offline; any later external worker or dashboard must be opt-in, local-only, and unable to block physics or alter authoritative match rules.
- **Proposed:** make P2 the fixed AI slot in an explicit future human-versus-AI mode, while preserving the present local two-player default.

Historical OpenSpec records may mention removed CPU/bridge work as history; those references are not runtime components or current integration APIs.

## Tests and documentation reliability

- **Current:** the workspace has 45 individual GDScript `SceneTree` test scripts under `tests/`. The README documents both individual invocations and a loop over `tests/test_*.gd`; there is no single dedicated test framework runner.
- **Current:** relevant tests include `test_player_controller.gd`, `test_player_jump.gd`, `test_dash.gd`, `test_player_wall_climb.gd`, `test_balloon_physics.gd`, `test_balloon_turns.gd`, `test_round_scoring.gd`, `test_full_match.gd`, `test_input_map.gd`, and `test_local_two_player_menu.gd`.
- **Historical / unverified:** a focused run during the preceding cleanup work reported failures in dash corner correction, balloon contact/impulse, dash rescue, player side-bound movement, and full-match scoring. Those results were not rerun as part of this audit and are not asserted as the current test state.
- **Historical / stale:** `docs/modules/player.md` still refers to the removed `test_cpu_controller.gd` and contains an older test result table. `docs/modules/match.md` says `_ready()` begins a match, while `arena.tscn` disables `start_match_on_ready` and the menu starts it via `restart_match()`. Source and current tests take precedence over these passages.

See [`README.md`](README.md), [`test_player_controller.gd`](tests/test_player_controller.gd), [`test_balloon_turns.gd`](tests/test_balloon_turns.gd), and [`test_full_match.gd`](tests/test_full_match.gd).

## Integration boundary summary

**Current:** there is no AI integration point. The safest future boundary is the input-source seam immediately before `PlayerController` consumes `PlayerInputReader` intents. A future agent should provide intent for P2 only and continue to use the existing controller, balloon, collision, turn, and score systems.

**Proposed:** deliver observations as a typed, immutable snapshot; use stable player IDs rather than serializing node references; keep match/physics authority in existing managers; and make inference/telemetry optional and offline. These are architecture recommendations, not current capabilities.
