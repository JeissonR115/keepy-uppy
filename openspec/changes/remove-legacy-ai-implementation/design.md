# Design

## Context

See [proposal.md](proposal.md) for motivation and scope. The current player scene attaches `CPUController` to the same `PlayerController` used by both humans. That controller switches between Input Map actions and CPU intents, while `MatchManager` and `BalloonController` contain additional bot-specific contact exceptions. The player movement techniques, collision shape, dash-rescue area, player action catalog, match scoring, and arena scenes are shared gameplay and must remain.

The main scene has no AI autoload, and `project.godot` declares only `AudioManager`. The normal menu currently offers one-player-versus-bot, two-player, and Test CPU flows; Python-policy configuration and bridge startup are managed from that menu. No general Python dependency manifest or AI plugin is present in the inspected project.

## Goals / Non-Goals

**Goals:**

- Leave one supported match flow: local Player 1 versus Player 2, using each player's existing remappable Input Map actions.
- Remove all runtime AI, CPU-opponent, simulation bridge, and navigation-only components and references.
- Keep shared movement, dash, jump, wall/climb, balloon physics, turn validation, scoring, arenas, HUD, controls, and local player interactions behaviorally unchanged.
- Make removal verifiable through project-load checks, local gameplay regression tests, and a final reference/dependency scan.

**Non-Goals:**

- Changing movement constants, controls, arena design, match rules, graphics, or audio.
- Removing Python or other general-purpose tools from outside the AI-specific example and tests.
- Replacing the removed opponent, bridge, or test mode with another automated solution.

## Decisions

### Preserve the shared player executor; make input human-only

Keep `PlayerController` and its movement/technique helpers as the single executor for both players. Remove its bot state, CPU component access, intent handling, and bot-only contact flag. Simplify `PlayerInputReader` to read the configured player's own Input Map actions, and remove only the `CPUController` node from `player_placeholder.tscn`. Do not replace movement with a new controller or alter the physical movement methods.

**Alternative considered:** Replace the player controller with a new local-only controller. Rejected because the existing controller already implements the shared gameplay and rewriting or duplicating it creates unnecessary movement-regression risk.

### Remove only opponent-specific match exceptions

In `MatchManager` and `BalloonController`, remove the conditions that special-case Player 2 when `bot_enabled` or `cpu_balloon_contact_suppressed` is set. Keep the ordinary expected-player comparison, simultaneous-contact resolution, dash-rescue handling, and scoring path for both players. Preserve the opening coin toss and all existing match settings.

**Alternative considered:** Keep bot flags disabled but leave the exception code. Rejected because it leaves dead AI-specific state and means normal two-player rules still depend on removed implementation details.

### Delete components whose only consumer is the CPU or its tooling

Remove the CPU brains/controller/intents/observations/predictors, navigation graph repository/overlay, bridge and simulation managers, Python-policy config/coordinator, simulation and debug scenes, bundled navigation graphs, Python bridge example, and AI-only test files. Remove their `.uid` sidecars with their scripts. The mixed `test_player_interaction.gd` retains its coin-toss, turn, contact, push, wall-boundary, and two-player input assertions; only its bot-driving section is removed or replaced with a local two-player assertion.

**Alternative considered:** Retain the autonomous opponent as an unlisted development feature. Rejected because it conflicts with the requested two-player-only product and leaves CPU code, tests, and references behind.

### Remove AI documentation and standalone AI history; retain general material

Delete the AI-only design/training guides, bridge protocol, CPU navigation data documentation, and completed Python-policy integration change record. Remove the AI capability specs and the standalone archived changes for `cpu-ai-bridge`, `stateful-cpu-opponent-ai`, `cpu-test-mode`, and `cpu-test-debug-panel-toggle`, as confirmed by the user. Rewrite current README and module documentation so they describe local two-player play; remove only AI-specific passages from mixed movement, UI, match, and reference-comparison docs. Keep general controls, movement, Python/tooling, and mixed historical records that do not exist solely to describe AI.

**Alternative considered:** Leave CPU-specific archives as a record. Rejected for the standalone AI-only records because the user explicitly confirmed their removal; mixed records are preserved to avoid erasing unrelated gameplay history.

## Risks / Trade-offs

- [Simplifying the input path could change player movement or remapped controls] → Preserve the same action catalog and technique executor; run the player control, movement, dash, wall, and settings tests for both player prefixes.
- [Removing bot contact exceptions could alter human contact handling] → Verify turn/fault resolution and normal/dash contacts for Player 1 and Player 2, including same-tick contacts.
- [Scenes, resources, or test scripts may still preload deleted files] → Search all project text and scene references after deletion, then run Godot headless project-load and relevant test checks.
- [Historical cleanup could remove unrelated design context] → Delete only AI-exclusive source/docs/spec/archive units; retain mixed records and shared gameplay assets.
- [The separate Python AI project may exist outside this repository] → Do not inspect or modify it; remove only this game's launcher, client example, and integration.

## Migration Plan

1. Remove CPU-only scene/menu wiring and bot-specific branches while preserving the shared local-player path.
2. Delete AI-only source, simulation/debug scenes, navigation data, bridge example, and AI-only tests; adapt mixed interaction coverage to local play.
3. Remove AI-only documentation, specs, and confirmed standalone history; revise current docs to state local two-player operation.
4. Search the repository for broken paths, AI-specific process/config/protocol references, and orphaned resources; fix only references directly caused by removal.
5. Run Godot 4.7 project import/headless load and focused gameplay tests. Exercise both players' movement, jump, dash, balloon contact, turn, serve, score, and match flow; record any manual checks that cannot be automated.

There is no save-data or user-configuration migration required: the Python policy settings are per-user optional configuration, and the normal project configuration has no AI autoload. Rollback, if needed, is a source-control revert of this removal change.
# Scope reconciliation (2026-11-26)

The CPU-removal decisions below are superseded by `enhance-tactical-cpu-opponent`; they are retained as historical rationale for completed cleanup only. Do not apply them to current runtime code or remove the heuristic opponent. This change's remaining open work is local two-player acceptance and reference verification, with CPU-related results interpreted in light of the active tactical-opponent change.

