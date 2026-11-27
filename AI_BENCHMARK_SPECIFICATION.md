# Keepy Uppy Heuristic Reference Benchmark

## Status and purpose

This specification defines a reproducible, offline benchmark for the defensive,
aggressive, balanced, and variable reference heuristics. It measures the
existing policy; it does not train a model, change policy weights, or establish
that a learned policy is needed.

The benchmark runs complete matches through `AIReferenceEpisodeRunner`,
`AIEpisodeRecord`, the existing player input/controller path, and the live
`MatchManager`. The episode record remains the source for observations,
commands, seed/configuration, duration, and terminal outcome. A separate,
versioned benchmark summary captures authoritative point/fault/set events from
`MatchManager` signals. Episode schema v2 is not changed.

## Experimental matrix

The matrix uses every ordered P1/P2 profile pairing:

| P1 profile | P2 profile | Coverage |
|---|---|---|
| defensive, aggressive, balanced, variable | defensive, aggressive, balanced, variable | 16 ordered pairings, including all self-play pairings and both seat assignments for every distinct pair |

Run each pairing on each valid arena in `ArenaCatalog`. For each arena and seed,
run the same ordered pairings with the same match configuration. For distinct
profiles, `(A, B)` and `(B, A)` are the mirrored seat comparison. Self-play
compares seat outcomes and behavior consistency; it cannot establish that one
identical policy beats itself.

The default match format is the project's normal `target_score` and
`sets_to_win` (currently 5 points and 3 sets). Every comparison cell must share
the same settings. Reduced formats are permitted only for smoke tests and must
be labeled `smoke_only`; they cannot support competitive conclusions.

The starting sample is 30 paired seeds per ordered pairing and arena, configurable
from 1 through the seed-pool limit of 64. At four registered arenas, a complete
30-seed matrix contains 1,920 matches per split. The tool reports the planned
and completed counts in the final report. A small or partial run is
useful for checking the harness only.

Both profile policies in a paired match use the match seed as their policy RNG
seed (`policy_seed_mode: shared_match_seed`). This keeps a variable profile's
seeded priorities stable when its P1/P2 seat is mirrored. The normal single
episode runner keeps its existing `seed` and `seed + 1` behavior unless this
benchmark option is selected.

## Seed policy and split isolation

The versioned seed manifest reserves disjoint pools:

| Split | Reserved match-seed range | Purpose |
|---|---:|---|
| Development | 10000–10063 | Diagnose and tune heuristic profiles |
| Held-out | 90000–90063 | One final evaluation after the candidate profiles are frozen |

Seed selection is deterministic and uses the first configured number of
consecutive seeds from the selected pool. All pairings and arenas reuse each
seed as a paired block. The existing match-owned RNG determines the opening
server; no physics, coin-toss rule, or gameplay randomness is overridden. The
report records the opening server so that side and serve balance can be checked.
For a comparison to be descriptively complete, each opening-server side must
occur in at least 25% of its complete paired seed blocks.

The CLI defaults to `development`. Held-out evaluation requires explicitly
selecting `held_out`, is written to a separate output location, and is never
included in development aggregation. Do not tune a profile after inspecting
held-out results; if tuning occurs, reserve a new held-out pool in a new
manifest version before the next final evaluation. Tests validate disjointness
without running held-out matches.

## Recorded outcomes and metric provenance

Every benchmark match must first have a complete `AIEpisodeRecord` that passes
the existing schema validator. Incomplete, truncated, discarded, corrupt, or
schema-incompatible episodes are counted separately and excluded from valid
metric denominators. The report stores the validated initial observation,
compact decision/action counts, and authoritative event sequence per match;
it does not duplicate every per-decision observation. To inspect a particular
decision trace, reproduce the selected cell with the reference-episode CLI and
its `--paired-profile-seeds true` option.

The benchmark event summary listens to these authoritative match events:

| Source | Recorded values | Metrics supported |
|---|---|---|
| `MatchManager.round_ended` | Point winner, current P1/P2 scores and sets, round number, `round_end_reason`, faulting player (if set), physics tick | Points awarded, point-ending reason, faulting side, point/round event counts |
| `MatchManager.downward_fault_replayed` | Faulting player, `point_deducted`, current scores/sets, round number, physics tick | Downward-fault count, consecutive-fault penalty count, affected side |
| `MatchManager.set_won` | Set winner, set scores, cumulative set counts, physics tick | Sets won/lost |
| Episode record | Match winner, final sets, duration ticks, profile pair, controlled side, arena, seed, decisions and commands | Match win rate, duration, decision/action use, configuration integrity |
| Seeded match setup | Opening server and initial configuration | First-server balance and initial-condition checks |

Points awarded by `round_ended` and points deducted by the repeated downward-hit
penalty are reported separately; a deduction is not silently relabeled as an
ordinary point awarded to the opponent. Faults and consecutive downward faults
come only from the corresponding match-authority signals. Do not infer missing
point history from the final match winner or final set count.

The report includes match win percentage, points awarded/conceded, downward
penalties, sets won/lost, authoritative fault counts by reason and player,
duration in physics ticks, decision/action counts (including jump and dash),
seed-to-seed variation, arena strata, side strata, valid/incomplete/discarded
counts, and opening-server balance. A metric is `unavailable` if its source was
not captured or its denominator is invalid.

## Aggregation and interpretation

- Report every ordered profile matchup by arena, side, and seed split; also
  report self-play separately.
- Compute 95% Wilson intervals for match win proportions.
- Compare distinct profiles with paired seed blocks and mirrored-side outcomes;
  report the mean paired score difference with a 95% normal-approximation
  interval, not just a pooled win percentage.
- Report points, sets, faults, penalties, and duration as observed totals and
  per-match rates, with seed-level mean and sample standard deviation. Keep
  arena and side strata visible; do not hide an arena-specific weakness in a
  global average.
- Treat comparisons as exploratory. No profile is declared superior from a
  point estimate or a sample with fewer than 30 complete paired seeds per
  comparison cell. A conclusion must include interval width, valid sample
  count, missing/incomplete count, seed/arena/side coverage, and the exact
  configuration.
- Self-play outcomes measure seat advantage and stability, not relative profile
  strength.

Cell classifications are `smoke_only`, `inconclusive_insufficient_seed_blocks`,
`inconclusive_incomplete_or_discarded_records`,
`inconclusive_opening_server_imbalance`, or `descriptive_only`. Even a complete
report is descriptive and exploratory; it does not automatically rank profiles.

## Strategic limitation signals

The benchmark can establish observed outcomes and action usage, such as a
profile losing more points to an authoritative fault reason, failing to finish
matches in a particular arena, or consuming dash/jump actions at a different
rate. These are diagnostic signals, not automatic causal diagnoses.

“Poor anticipation”, “bad positioning”, “unnecessary jump”, and similar labels
remain hypotheses unless supported by the recorded observation, selected
intent/command, subsequent authoritative events, and repeated held-out
comparisons. Losing matches alone is not evidence that Machine Learning or
Reinforcement Learning is necessary.

A measurable limitation requires:

1. A reproducible development-set signal in a named matchup/arena/side metric.
2. Sufficient complete paired seed blocks and reported uncertainty; incomplete
   runs cannot inflate the valid sample count.
3. Confirmation on the frozen held-out split without tuning on those results.
4. A concrete explanation tied to recorded actions and authoritative events,
   or an explicit statement that the cause remains unknown.

If held-out evaluation is used to tune a profile, it is no longer held-out.
Reserve a new manifest version before another final evaluation.

## Quality and reproducibility checks

The benchmark must reject overlapping seed pools, unsupported profiles/arenas,
invalid match formats, duplicate matrix cells, stale or invalid episode
records, mismatched initial configurations, and event summaries that disagree
with authoritative terminal outcomes. Each report records benchmark/schema
versions, Godot version, split, selected seeds, profile matrix, arena IDs,
match settings, planned/completed counts, and episode/event schema versions.

Run the complete development benchmark with:

```sh
godot --headless --path . --script res://tools/ai/run_reference_benchmark.gd -- \
  --split development --seeds-per-cell 30
```

Final held-out evaluation is explicit and stored separately:

```sh
godot --headless --path . --script res://tools/ai/run_reference_benchmark.gd -- \
  --split held_out --seeds-per-cell 30
```

Smoke tests may reduce `--target-score` and `--sets-to-win`; those reports are
always marked `smoke_only`. Reports are written to
`user://ai_benchmarks/<split>/<run-name>.json`, are capped at 32 MiB, and are
never overwritten. The CLI uses all valid arenas registered in `ArenaCatalog`.

Output is local and bounded. No game runtime dependency, network service,
physics change, rule change, profile alteration, or ML/RL runtime is introduced.
The benchmark must remain opt-in and must not run during ordinary gameplay.

## Reproducing a selected decision trace

The aggregate report retains compact per-match outcomes and action counts so
that a complete matrix remains bounded. A specific cell can be rerun with the
same arena, match seed, P1/P2 profiles, format, and shared policy seed:

```sh
godot --headless --path . --script res://tools/ai/run_reference_episodes.gd -- \
  --profile balanced --side player_1 --opponent-profile defensive \
  --arena primary-flat --seed 10000 --count 1 \
  --paired-profile-seeds true
```

The regular reference-episode exporter stores full validated decision records
under `user://ai_episodes/`; those traces remain separate from benchmark
aggregates and held-out results.

## Known limitations and minimum data change

Episode schema v2 stores both sides' observations/commands and the final
authoritative match outcome, but not a full sequence of point, fault, or set
events. The minimum extension is a separate benchmark-summary schema populated
from `round_ended`, `downward_fault_replayed`, and `set_won`; it preserves
backwards compatibility with existing episode records and JSONL exports.

The reference policy emits physical input intent rather than a discrete “hit”
action. The benchmark can measure observed outcomes and commands but cannot
prove that a missed contact was caused specifically by trajectory prediction,
positioning, or command choice without further analysis. The trajectory
predictor remains an estimate; no predicted outcome is scored as authoritative.
