# Tasks

## 1. Audit and integration contract

- [ ] 1.1 Create `AI_INTEGRATION_AUDIT.md` in the project root with the verified Godot version, scene tree, player/match/balloon/arena/control ownership, signals, test entry points, removed-AI status, and stale-document discrepancies; label current facts versus unverified claims and cross-check every current path against the workspace.
- [ ] 1.2 Create `AI_INTEGRATION_ARCHITECTURE.md` with a component diagram and data/action flow for the future Player 2 opponent, preserving the local two-player default and shared movement executor; verify the diagram matches `main.tscn`, `arena.tscn`, `PlayerController`, `MatchManager`, and the documented offline-only constraint.

## 2. Observation and action contracts

- [ ] 2.1 Create `AI_DATA_DICTIONARY.md` with exact current property names, GDScript types, source paths/nodes, retrieval method, and update cadence; label each item as existing, derived, or proposed, and verify existing names against their declarations rather than module prose.
- [ ] 2.2 Create `AI_ACTION_SPECIFICATION.md` describing continuous axes, jump press/hold semantics, dash edge semantics, grab hold, combined intents, and safe waiting; distinguish controller-enforced conditions from policy estimates and verify the action list against `PlayerActionCatalog`, `PlayerInputReader`, and `PlayerController`.

## 3. Training and local runtime options

- [ ] 3.1 Create `AI_TRAINING_DESIGN.md` describing a hand-authored utility baseline, optional supervised prediction and later RL, versioned offline data, episode generation prerequisites, reward shaping, evaluation opponents, and memory reset boundaries; verify that no existing model, dataset, seed API, or training harness is presented as current.
- [ ] 3.2 Create `AI_COMMUNICATION_PROTOCOL.md` comparing in-process GDScript, optional loopback Python/TCP, ONNX/GDExtension, UDP, and WebSocket; document a proposed versioned request/response format, framing, cadence, stale-action rejection, disconnect/restart behavior, offline operation, and Windows/Linux packaging checks, explicitly noting that no transport or dependency currently exists.

## 4. Observability and delivery roadmap

- [ ] 4.1 Create `AI_DASHBOARD_SPECIFICATION.md` for an opt-in, read-only, independent local dashboard, including the telemetry fields, update rate, transport, bounded/drop behavior, connection loss, and proof that a closed dashboard cannot affect gameplay.
- [ ] 4.2 Create `AI_IMPLEMENTATION_ROADMAP.md` with sequenced future phases, dependencies, tests, and acceptance criteria from input-source seam through local policy, optional training/inference, dashboard, and packaging; keep the roadmap explicitly prospective and include preservation of local two-player mode.
- [ ] 4.3 Cross-check all eight root documents against source and each other, verify links and terminology, confirm no GDScript/scene/project-setting/dependency changes were made, run `openspec validate plan-ai-opponent-integration --type change` and `git diff --check`, and record any test results as current only if rerun during that phase.

## Workflow follow-up

- Run `/opsx-apply plan-ai-opponent-integration` when ready to create the eight root-level documents.
- Archive the change only after the documentation is reviewed and accepted.
