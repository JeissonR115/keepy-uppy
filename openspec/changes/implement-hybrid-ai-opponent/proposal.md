# Proposal

## Why

Keepy Uppy currently supports local keyboard play only: `PlayerInputReader` reads Input Map actions directly, while `PlayerController`, `BalloonController`, and `MatchManager` own movement, contact physics, turns, and outcomes. A dedicated, optional Player 2 opponent is needed to provide an offline human-versus-AI mode without bypassing those owners or disrupting local two-player play.

## What Changes

- Add an explicit Player 2 AI input source and an immutable observation boundary, keeping the existing player controller and match systems authoritative.
- Add a deterministic utility-policy baseline with trajectory estimates grounded in current balloon parameters and arena geometry, configurable difficulty and style, bounded match-local opponent memory, and inspectable action scores/reasons.
- Define an offline training and evaluation path. Treat learned policies as distinct from heuristics; gate model use on reproducible held-out evaluation and verified local runtime compatibility. Keep Python/RL training and model inference optional rather than required for launching or playing.
- Add an optional local-browser telemetry dashboard that is read-only, loopback-only, bounded, and unable to affect gameplay.
- Preserve the existing two-player default, movement physics, turn/fault resolution, scoring, and sets. Correct the stale `round-scoring` requirement to describe current behavior; do not change scoring code.
- Deliver the work in gated phases, validating each phase before proceeding to dependent work. Do not add a remote service, Internet dependency, or unconditional ML/runtime package.

## Capabilities

### New Capabilities

- `ai-opponent`: Opt-in P2 control, observations, trajectory prediction, utility decisions, difficulty/styles, rule-safe actions, and bounded rival adaptation.
- `ai-learning`: Offline episode/data generation and training/evaluation, plus optional verified local inference distinct from heuristic behavior.
- `ai-dashboard`: Optional local-browser monitoring of bounded, read-only AI telemetry without gameplay control or dependency.

### Modified Capabilities

- `round-scoring`: Align the written ground-contact requirement with current `MatchManager` behavior: in an ordinary rally the last valid toucher receives the point; fault outcomes follow the existing fault resolution. No runtime scoring change is proposed.

## Impact

- Likely runtime integration points: `src/models/player/player_input_reader.gd`, `src/models/player/player_controller.gd`, `src/managers/match_manager.gd`, `src/models/balloon/balloon_controller.gd`, `src/managers/level_manager.gd`, `src/scenes/ui/menus/player_count_menu.gd`, and the corresponding scenes.
- Likely additions: AI command/observation/policy modules, focused GDScript tests, optional offline Python training utilities, dashboard telemetry/UI, and documentation for configuration, training, and platform support.
- Existing relevant contracts: `player-control`, `balloon-interaction`, and `round-scoring`; existing code remains authoritative for all physical and match outcomes.
- No new runtime or network dependency is assumed. Any optional worker/dashboard transport and model format must be selected and verified for offline Windows/Linux use before implementation.
