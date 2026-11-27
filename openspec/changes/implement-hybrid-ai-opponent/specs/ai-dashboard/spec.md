# Spec Delta

## Purpose

Provides an optional local-browser view of AI decisions and match telemetry for diagnosis without giving the dashboard control over gameplay.

## ADDED Requirements

### Requirement: Dashboard is explicitly optional and local
The dashboard SHALL be disabled by default, accessible only through a local interface, and SHALL NOT require Internet access or a remote service.

#### Scenario: Dashboard is disabled
- **WHEN** a match starts with dashboard telemetry disabled
- **THEN** no dashboard process, listener, or telemetry queue is started

#### Scenario: Dashboard is enabled
- **WHEN** a developer explicitly enables the dashboard
- **THEN** the browser view and telemetry interface are restricted to the local machine

### Requirement: Dashboard presents decision and match telemetry
The dashboard SHALL present current match status, both player positions, balloon position and estimated path, AI intent/action, decision reasons and candidate scores, rival tendencies, difficulty/style, latency, and model status when available.

#### Scenario: Inspect a current decision
- **WHEN** a valid telemetry snapshot arrives
- **THEN** the dashboard shows the associated match state, current and proposed next intent, action evaluation, prediction, and policy configuration

#### Scenario: Telemetry omits a metric
- **WHEN** a model state or timing metric is unavailable
- **THEN** the dashboard marks it unavailable instead of displaying a fabricated value

### Requirement: Dashboard distinguishes facts from estimates
The dashboard SHALL label engine-reported state separately from predicted trajectories, inferred rival tendencies, and proposed future actions.

#### Scenario: Display a trajectory
- **WHEN** a predicted balloon path is shown
- **THEN** it is identified as an estimate and does not imply an authoritative collision or match outcome

#### Scenario: Display a future intent
- **WHEN** a next action is shown
- **THEN** it is identified as a policy proposal rather than a guaranteed command

### Requirement: Dashboard cannot control gameplay
The telemetry interface SHALL be read-only and SHALL NOT accept player commands, AI actions, rule changes, or match-state mutations from the browser.

#### Scenario: Browser sends an input
- **WHEN** the dashboard submits a gameplay or match-control request
- **THEN** the game rejects it and authoritative gameplay state is unchanged

#### Scenario: Dashboard closes during play
- **WHEN** the browser, dashboard process, or telemetry receiver closes or fails
- **THEN** the AI and match continue without waiting for dashboard recovery

### Requirement: Telemetry is bounded and non-blocking
Dashboard telemetry SHALL use bounded, best-effort delivery and SHALL NOT block the game physics loop or accumulate an unbounded history.

#### Scenario: Receiver is slow or absent
- **WHEN** snapshots cannot be delivered or consumed promptly
- **THEN** old telemetry may be dropped and gameplay continues without a growing backlog

#### Scenario: Dashboard displays history
- **WHEN** decision history is shown
- **THEN** the retained history has a finite bound and older entries are discarded

### Requirement: Dashboard protects local data
Telemetry SHALL contain only the minimum match and policy information needed for monitoring and SHALL exclude personal data, control bindings, and remote destinations.

#### Scenario: Publish a telemetry snapshot
- **WHEN** the game sends a dashboard update
- **THEN** it contains no keyboard bindings, personal identifiers, training records, or non-local network destination
