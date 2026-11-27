# Proposal

## Scope reconciliation (2026-11-26)

The CPU-deletion scope in this proposal is superseded by the active `enhance-tactical-cpu-opponent` change. The completed tasks below remain a historical record of the two-player cleanup and prior AI removals; they do not authorize additional CPU deletion. Preserve the current heuristic opponent and its shared input/movement path while tactical navigation is implemented. The remaining tasks in this change are limited to acceptance of local two-player gameplay and stale-reference verification that does not remove or disable the opponent.

## Why

Keepy Uppy currently includes local CPU opponents, a Test CPU mode, a Godot–Python bridge, and a Python-policy launcher, although the intended game is local multiplayer for two human players. These AI-only systems also add branches to shared player, balloon, and match code; removing those branches will restore a straightforward two-player-only game while preserving its existing movement and match rules.

## What Changes

- **BREAKING:** Remove the one-player-versus-bot and Test CPU menu flows; the playable mode will be local two-player only.
- Delete the CPU brains, intent/observation/navigation/simulation systems, bridge and Python-policy integration, their scenes, navigation data, examples, and AI-only tests.
- Remove bot-specific paths from shared player input, movement, match, and balloon-contact code while keeping the shared player physics, local controls, valid-contact/turn rules, and two-player interactions intact.
- Remove AI-specific technical documentation, active specs, and standalone historical OpenSpec records, including the completed Python-policy integration record. Keep general Python tooling and mixed historical records unless they exist solely to describe the removed AI.
- Update current documentation and tests to describe and verify only local two-player gameplay. Do not introduce a replacement opponent, AI, or dependency.

## Capabilities

### New Capabilities

- `local-two-player-mode`: The game offers and runs local matches controlled by two human players, without starting an AI process or network bridge.

### Modified Capabilities

- `cpu-ai-bridge`: Remove the bridge, remote/local CPU-brain, headless simulation, navigation, and protocol requirements; this capability is no longer part of the game.
- `cpu-test-mode`: Remove autonomous CPU navigation and its test mode.
- `cpu-test-debug-ui`: Remove the Test CPU-only debug interface.

## Impact

The main touchpoints are `src/models/player/player_controller.gd`, `player_input_reader.gd`, `player_placeholder.tscn`, `src/managers/match_manager.gd`, `src/models/balloon/balloon_controller.gd`, and the player-count menu. AI-only areas include CPU/Python-policy managers and player models, simulation/debug scenes, `data/nav_graphs/`, `examples/cpu_bridge_client.py`, CPU/Python-policy tests, and AI documentation. `project.godot` currently has only the audio autoload and no AI plugin or dependency declaration; the plan is to leave normal movement, scoring, turns, arenas, controls, and two-player input behavior unchanged.
