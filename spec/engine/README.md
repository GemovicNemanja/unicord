# Engine

What `UnicordEngine` computes from a tracker's entries: time and the logical day, buckets, aggregation and coverage, goals, schedules and due states, streaks, the consistency score, formulas and rules. This area formalizes `PLAN.md` §6, the computing half of §4.5, and the engine readings the universality stress test settled. It governs no file a person keeps, so it defines no versioned format.

Changes here are not gated (`AGENTS.md` §7): fixtures merge on green, and a pull request that changes a case's expected outcome lists it under Changed expectations.

## Documents

| File | What it states |
|---|---|
| [`fixtures.md`](fixtures.md) | The engine case: a scenario, one engine call and the expected result, with variants |
| [`case.schema.json`](case.schema.json) | The shape of one engine case, the single source for its members |
| [`time.md`](time.md) | Time: the logical day and its window across offset changes, today, clocks under a heading, periods, buckets and rolling windows, and the time case |
| [`time-case.schema.json`](time-case.schema.json) | The shape of one time case |
| [`template-case.schema.json`](template-case.schema.json) | The shape of one template case: a built-in template's examples and the values they give ([`fixtures.md`](fixtures.md#template-cases)) |
| [`requests.md`](requests.md) | The engine design's requests to the format and the index, each accepted or rejected |
| [`defaults.md`](defaults.md) | The five default rules that are settings, and the defaults a tracker file takes when it writes no key |
| [`evaluation.md`](evaluation.md) | Formula evaluation: the number model, missing values, function readings, time readings, scopes and the evaluation order |
| [`aggregation.md`](aggregation.md) | Values up the levels: roll-ups, weighting, sessions across the rollover, empty days, partitions and universes |
| [`checklists.md`](checklists.md) | A `multiple` choice's options as the union of a day's entries, `share_of_options`, goals on a day metric and partial credit |
| [`goals.md`](goals.md) | Goals period by period: the version that judges a period, what is left inside an open one, credit, and targets in a file's own units |
| [`schedules.md`](schedules.md) | Slots, due windows and the overdue state, goal days, streak units and runs, and the all-goals-met reading |
| [`rules.md`](rules.md) | Rule evaluation: evaluation points, partitions, edge state and effects |
| [`panels.md`](panels.md) | A dashboard panel computed: its chart, span and buckets, values with coverage, goal states and lines, marks, trends, comparisons, groups and the summary |

The rest of `PLAN.md` §6 (comparisons, anchored and custom spans, times of day on a circle, goal pace's at-risk and cannot-be-met states, the score's calibration, row-level records and the new-record badge, firsts, narration, correlations) is stated there; the pull request that builds a part moves it into these documents with its fixtures.

## Readings the stress test settled

The stress test found 35 places where two careful readers computed different values. Each is settled by one rule, proved by a fixture case in the area the reading belongs to. This area holds the readings that decide a computed value or state: the number model; missing values and three-valued logic; weekday and month numbers; the floored `mod`; inclusive bounds; instants against days; sample statistics, percentiles, `ema` and `eta`; lookups outside their table; time fields and the zone of `date`, `hour` and `minute`; the scope of `now` metrics; future-dated entries; `prev()` chains and the evaluation order; partition binding and the `all` value; empty-day defaults; sessions split across the rollover; entry weighting and windowed counts; universes with archived items and filtered firsts; streak defaults; slot matching by window; `measure: days`; the all-goals-met reading; rule evaluation and the refusal by `valid`.

The readings about what a file may say are `spec/format`'s: map key grammar, lexical scope, positional `min` and `max`, result kinds and charts, the plain decimal, row scope and row bounds, `@self`, collection names in formulas, option words, and `sources` per path.

## Fixture manifests

Every manifest is a Keel fixture manifest whose cases are engine cases ([`fixtures.md`](fixtures.md)), except `fixtures/time.json`, whose cases are time cases ([`time.md`](time.md)). Each case's `expected` holds the members of the call's result that the case checks.

| Manifest | Cases |
|---|---|
| `fixtures/time.json` | Day windows across one-hour and 30-minute offset changes, rollovers inside gaps and overlaps, today in the zone you are in, clocks under a heading, week and year starts, bucket states and days, the first partial period and rolling windows ([`time.md`](time.md)) |
| `fixtures/defaults.json` | The five default rules, each with its default and, where the setting's other value is settled, that value ([`defaults.md`](defaults.md)) |
| `fixtures/evaluation.json` | The number model, missing values, function and time readings, days and time since a match, trends that break at gaps, `now` scopes, future-dated entries and the evaluation order ([`evaluation.md`](evaluation.md)) |
| `fixtures/aggregation.json` | Empty-day defaults, entry weighting, windowed counts, split sessions, partitions and universes ([`aggregation.md`](aggregation.md)) |
| `fixtures/checklists.json` | A day logged in two entries, its options' share, words outside the list, former and retired options, and a day partly done ([`checklists.md`](checklists.md)) |
| `fixtures/goals.json` | What is left of an `at_most` and an `at_least` target inside an open period, credit, values and targets in a file's own units, and days met in a week ([`goals.md`](goals.md)) |
| `fixtures/schedules.json` | Streak defaults, slot matching and slot states, due windows on fixed-day and quota versions, `measure: days`, streak units on fixed-day, quota and unscheduled trackers with skips, pauses, forgiveness, freezes and grace days, and all goals met ([`schedules.md`](schedules.md)) |
| `fixtures/rules.json` | Entry rules with `warn`, `refuse` and `valid`, edge-triggered day rules, and rules per partition ([`rules.md`](rules.md)) |
| `fixtures/panels.json` | The series of a chart of several on their scales, one per tracker of `trackers`, a day missing from one series only, and the pace of today's goal period, a day's by the clock ([`panels.md`](panels.md)) |
| `fixtures/defines.json` | Every body of the standard define pack, `spec/format/defines/standard.md`, evaluated on values that show its rule |

## Tests

`UnicordEngine`'s tests run every case of the calls the engine computes; its `AGENTS.md` lists them, and the cases it does not compute yet. A time case calls the time rules directly, since it needs no files. For every other case they build each scenario's files, parse them with `UnicordFormat` into an in-memory implementation of the engine's input port, make the call and compare. A case therefore checks the parser, the placement of entries on days and the computation together (`PLAN.md` §6.1). The module's `AGENTS.md` lists the manifests its tests load.
