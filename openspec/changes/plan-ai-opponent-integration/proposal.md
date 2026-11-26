# Proposal

## Why

Keepy Uppy currently runs as a local two-player game, and its previous AI implementation and communication bridge have been removed. A future opponent must be designed against the real player, balloon, match, input, and arena contracts so implementation does not duplicate physics or weaken turn and scoring rules.

## What Changes

- Produce eight root-level technical documents: `AI_INTEGRATION_AUDIT.md`, `AI_INTEGRATION_ARCHITECTURE.md`, `AI_DATA_DICTIONARY.md`, `AI_ACTION_SPECIFICATION.md`, `AI_TRAINING_DESIGN.md`, `AI_COMMUNICATION_PROTOCOL.md`, `AI_DASHBOARD_SPECIFICATION.md`, and `AI_IMPLEMENTATION_ROADMAP.md`.
- Ground descriptions of existing behavior in the current Godot project and label proposed components, inferred values, and unresolved validation separately.
- Document a future single-player-versus-AI mode with Player 1 human and Player 2 controlled by the AI; preserve the current local two-player mode as the default.
- Recommend an offline-capable architecture and compare in-process GDScript, optional local Python/TCP inference, and ONNX-based inference without adding code, dependencies, models, services, or configuration.
- Record known gaps and stale documentation rather than treating unverified claims as current behavior.

## Capabilities

### New Capabilities

None. This change produces design and audit documents only; it does not introduce game behavior.

### Modified Capabilities

None. `skip_specs: true` is set in this change's `.openspec.yaml` because no runtime behavior or capability contract changes.

## Impact

- Planned documentation outputs are the eight Markdown files listed above, located at the project root.
- Source reviewed for factual grounding includes `project.godot`, the main and arena scenes, player and balloon controllers, movement techniques, `MatchManager`, `LevelManager`, controls, arena resources, existing tests, and current module documentation.
- No GDScript, scenes, project settings, dependencies, or external processes are to be changed as part of this documentation work.
