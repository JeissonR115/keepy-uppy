# Tasks

## 1. Restore the human-only match flow

- [x] 1.1 Remove the one-player-versus-bot and Test CPU menu choices and all Python-policy startup/lifecycle wiring; update the menu and README tests/docs and verify only the two-player local match flow is selectable.
- [x] 1.2 Remove CPU state and intent branches from the shared player scene, `PlayerController`, and `PlayerInputReader`; preserve the existing movement executor and Input Map actions, then run focused movement, jump, dash, climb, and remappable-control tests for both players.
- [x] 1.3 Remove bot-only contact suppression and Player 2 exceptions from balloon and match handling; retain normal turn validation and scoring, then run contact, dash-rescue, turn, coin-toss, and `test_player_interaction.gd` checks for local play.

## 2. Remove AI-only runtime and test components

- [x] 2.1 Delete CPU brains/controllers/intents/predictors, navigation graph systems and data, bridge/simulation/Python-policy managers, debug and simulation scenes, and the Python bridge example, including associated `.uid` files; verify no surviving scene, script, resource, or project setting references those paths.
- [x] 2.2 Delete tests dedicated to CPU, navigation, bridge, simulation, and Python-policy behavior; retain and adapt mixed local-gameplay tests, then run the remaining focused local-player, balloon, match, and menu tests.

## 3. Remove AI-specific documentation and history

- [x] 3.1 Delete AI-only design/training guides, the bridge protocol, CPU navigation documentation, and Python-policy setup instructions; update README and current player, UI, and match module docs, then verify every documented command and mode refers only to the local game.
- [x] 3.2 Remove the CPU/bridge/test-mode capability specs, the completed Python-policy integration change, and the confirmed standalone archived AI changes; verify with `openspec list --specs` and a targeted scan that no removed capability or standalone AI archive remains.
- [x] 3.3 Remove only AI-specific passages from mixed movement and reference-comparison documentation; verify those files still describe the retained movement/control behavior without documenting an available bot.

## 4. Verify the two-player-only project

- [ ] 4.1 Open/import the project in configured Godot 4.7 headless mode and run the focused retained regression suite; verify there are no missing resources, invalid script paths, parse errors, or test failures.
- [ ] 4.2 Exercise a full local two-player match and verify both players' movement, jump, dash, collision, balloon contacts, turn/serve transitions, scoring, sets, menu controls, and remapping; record any manual checks that cannot be automated.
- [x] 4.3 Search runtime code, scenes, settings, tests, and current documentation for stale AI processes, sockets, config, resources, or references; verify the default match starts without Python or a listener and document any intentional terms in the removal record or preserved mixed history.

## Historical reference note

This removal change intentionally names deleted AI components to record its scope. Broader archived OpenSpec changes may retain CPU-related names in historical descriptions or test plans; those records were preserved because they cover unrelated game work and do not describe current runtime capabilities.

## Workflow follow-up

- Archive this change after implementation review and acceptance.
