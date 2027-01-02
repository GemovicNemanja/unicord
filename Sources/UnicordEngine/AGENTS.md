# Agent rules — UnicordEngine

`UnicordEngine` turns entries into numbers, states and sentences: time and the logical day, periods and buckets, aggregation with coverage, goals, schedules and due, streaks, the consistency score, formula evaluation, records, firsts and narration. It implements `PLAN.md` §6 and the `spec/engine` area.

## Purpose

- Answer the engine calls of `PLAN.md` §6.1 (`series`, `today`, `goal`, `streak`, `consistency`, `records`, `firsts`, `evaluate`, `rules`, `correlate`) from data read through one input port.
- Keep every number honest: missing is not zero, every aggregate reports its coverage, and a goal judged on incomplete data can be uncertain (I4). Each period is judged by the goal version in force at its start (I21).

## Boundaries

- **Owns:** the meaning of periods, stats, goals, schedules, streaks and judgements; the input port protocol the store implements.
- **Depends on:** `UnicordFormat`, for the parsed model and the expression grammar.
- **Must not depend on:** `UnicordStore`, `UnicordService`, `UnicordMCP`, UI or system frameworks, `FileManager`, `Date()`, `TimeZone.current`, `Locale.current` or the network. The clock and the time zone are inputs. `make conventions` refuses the imports and calls.
- **Platform code:** none. It builds and tests on Linux.
- **Sign-off gates:** none for `spec/engine` fixtures, which merge on green; a pull request that changes a case's expected outcome lists it under Changed expectations. Goal and schedule changes that would re-judge a past period are protected changes (Data-destroying gate where they rewrite files).

## Public API

Each public type and call is listed here, with the spec section it implements, in the pull request that adds it.

- **Days and zones** (`spec/engine/time.md`): `Day` (days since 1970-01-01; civil dates; `Weekday`), `ClockTime`, `Instant` (UTC milliseconds), `Zone` (a named IANA zone; `resolve` gives a `WallClockResolution`: `exact`, `ambiguous` or `nonexistent`).
- **The logical day** (`time.md`): `DayBoundary` with `window(of:)`, `day(containing:)`, `resolve(_:offsetSeconds:under:)` and the static `rollover(tracker:settings:)` and `today(at:device:home:rollover:settings:)`; `DayWindow`, `LogicalDayZone`, `TimeSettings`.
- **Periods** (`time.md`): `Period`, `MonthDay`, `DaySpan`, `PeriodCalendar` (`span(of:containing:)`, `buckets(of:covering:origin:today:)`), `Bucket` (`countedDays(origin:todayHasData:)`, `isFirstPartial(from:)`), `BucketState`, `RollingWindow`.
- **Today's numbers** (decision record 0028; `spec/format/tracker.md`, Roles; `judgement.md`; `spec/engine/aggregation.md`): `TrackerRules` reads a definition's primary, reducer (a name, the map form or a field's own `aggregate`), stock and partitions (`sum_of_lasts`), `day.empty`, goals and streak (`Streak`).
- **Pipelines:** a pipeline's day level is `reducer` and its period level `periodReducer`, with `weighsEntries` for `weight: entry`; `combine` joins the days' values over a period.
- **The primary** is the roles' default when the file writes none: a field, a map key, `dur`, or a computed path, which is left uncertain. `Reading` is one entry's contribution, keeping its line so a goal can judge another path.
- **Goals:** `Goal` and `GoalVersion`, with its `Period`, `Measure`, `Comparator` and `where` `Predicate` (a field that holds, `==` and `!=` with a literal, and `<`, `<=`, `>` and `>=` against a number, converted from the unit written after it; a panel's `where` is the same).
- **`TodayNumbers`** gives `reduce` (a `Reduced`, missing never zero, an open day never filled), `today` (a partitioned stock's sum of latest values), the `goal` shown (`GoalStanding`) and the current `streak`.
- **Units** (`spec/format/units.md`, Scopes): `Units` converts through the tracker's own units, then `registry.md`'s (`TrackerRules(_:registry:)`), then the built-in registry, for values, quoted targets and day predicates.
- **Judgement** (`spec/engine/goals.md`, `schedules.md`, `defaults.md`): `History` holds one tracker's rules, readings, today and `JudgementSettings` (`judgement.first_partial_period`, `judgement.prorate_excused`, `judgement.backfills_in_streaks`, the week start).
  `periods(of:from:through:)` and `current(_:)` give `JudgedPeriod`s, each with its state, value, comparator after conversion, proration and a taper's pace line (`GoalVersion.by`, `startValue`; `goals.md`, Limits that taper), credit and `remaining`. `measure: days` reads `days_meeting` as a goal name or a `DayPredicate`.
- **Schedules** (`spec/engine/schedules.md`): `Schedule` reads each version's `Family` (fixed days by `daily`, `weekdays`, `every_days` or a `due` predicate over `d`; calendar quotas; `after_last` and `after_last_days` intervals, whole days or seconds), its `paused` ranges, its `due_window_days`, and a fixed-day version's `at` slots in clock order with `window_minutes`.
- **Slots:** `Formulas.slots(on:)` gives a due day's `Slot`s, each with its clock, instant, `Slot.State` as of now (`onTime`, `early`, `late`, `upcoming`, `overdue`, `missed`) and the entry it took; `slot_state` and `slot_time` of `@self` read them.
- **Streaks:** `Formulas.streak()` gives a `StreakResult`: every unit with its state, the current run, the longest and every run, by the unit the `Schedule` decides (a day, a quota's period, or one interval, with `interval` set) or the file writes.
  `Streak` reads the threshold, `skip`, `excused`, `never_miss_twice`, `freezes: {count, per}` (`Streak.Freezes`) and `grace_days`; a frozen miss is `frozen`. `History.streak()` gives the same without a `due` predicate, which it leaves out.
- **Today states:** `Formulas.due()` gives a tracker's `DueRow`s in their order: each unit `overdue`, `due`, `dueSoon` or `done` today, with its first day and the entry that satisfied it; on a version with slots, one row per slot of today, its `slot` carrying the slot's own state.
- **Formulas** (`spec/engine/evaluation.md`, What is computed): `TrackerRules.metrics` holds each declared `Metric` with its parsed formula and level, and `computed` the entry's computed fields.
  `Formulas(history:boundary:now:)` evaluates an `Expression` at a day, a bucket, now or the current bucket of a declared period as of now (`Level.nowIn`; `evaluate(_:at:)`), a metric at its level (`metric(_:on:)`, `metric(_:over:)`, a `now` metric in its `Metric.period`) and a day metric's series with its gaps (`series(_:from:through:)`), each a `FormulaValue`;
  what it does not compute is `uncertain`. Its reducers read the elements a scope sees, one per entry or one per day of a day metric (`evaluation.md`, Scopes).
- **Days met:** `History.daysMet(_:)` gives a day goal's days met this week and the days judged so far, a `partial` day among them (`spec/engine/goals.md`).
- **Checklists** (`spec/engine/checklists.md`): a `multiple` choice read as a path is a `FormulaValue.list` of its options, an entry's or the union of a day's or a bucket's entries; `share_of_options` is the share of its declared options that union holds.
  A goal whose `field` names a day metric is judged by the metric on each day, through the `boundary` and `now` a `History` holds (`Formulas` gives its own; without them such a goal is uncertain). `GoalVersion.partialCredit` makes a closed period short of its target `JudgedPeriod.State.partial`.
- **`TodayNumbers.goals`** gives every goal in force today as a `GoalStanding` with its target, `remaining` and the period's last day.
- **Open periods:** an `at_least` goal is met inside its period, any other only once it closes; a streak counts closed units, and the open unit only once met.
- **Panels** (`spec/engine/panels.md`): `Panel` resolves a dashboard panel's keys against its tracker's `view` and the defaults, naming `chart_unsupported` and `panel_invalid` and flagging what it does not compute.
  `Formulas.panel(_:)` gives a `PanelResult`: the span, each bucket as a `SeriesBucket` with its coverage, goal state and mark, the whole span, a metric's value, today's goal period and its line, trend, comparison, groups, streak and the `Summary` a sentence states. `Formulas.buckets(_:of:from:through:calendar:)` runs a `Selection` over buckets alone.
  A query panel's keys are a `Query`; its result's `table` is a `PanelResult.Table`, a row a group with its size and its value in each column (`panels.md`, Query panels). A `stat: records` panel's `records` are `PanelResult.Record`s, one not computed saying so with no value (`panels.md`, Records).
  A panel of `series`, or of `trackers` on `line` or `bars`, holds each as a `Panel.Series` with its tracker, `Selection` (its `seriesFilter` holding with the panel's `where`), chart and `Panel.Axis`, and `goalSeries`, the one its goal judges.
  `Panel(_:dashboardPeriod:rules:trackers:)` takes every tracker's rules by the name written, raising `panel_axis_mismatch` and `link_unresolved`.
  `Formulas.panel(_:trackers:)`, on the panel's tracker or its first series', gives each a `PanelResult.Series` read by its own tracker over the shared buckets; `show: [pace]` on `progress` and `ring` gives a `PanelResult.Pace`, whose `share` of a day is read off `now` against the day's window from the `DayBoundary`, and of a longer period counts whole days (`panels.md`, Series and Pace).
- **Uncertain, never guessed:** a reducer, goal measure, filter, schedule family or streak rule these types do not compute makes its number uncertain; earned freezes (`freezes: {earned_every}`), a sub-day interval, a paused interval, a version with slots or a goal whose period is not the streak's unit leaves the streak out, and a partitioned tracker its Today rows.
  `at` without `window_minutes`, on a quota or interval version, with `due_window_days` or with a clock twice leaves the schedule unsupported; a day's slots are uncertain under a streak threshold written as a day predicate and when an eligible entry has no time.

## Internal patterns

- Nothing in the engine knows what a tracker is about. It reads field kinds, roles and declared keys only; no code names a template, a field or a unit of a particular domain.
- Period maths uses integer day numbers and UTC millisecond instants; iteration order is fixed so fixtures compare exactly.
- No stored incremental state: history-dependent results are recomputed from per-day roll-ups.
- Every number carries the narration that explains it: the goal version, the entries counted and those left out.

## Test expectations

- Tests in `Tests/UnicordEngineTests/` run every `spec/engine` case through the real parser into an in-memory port, except time cases, which call the time rules directly; list each manifest here as it is used.
- Manifests loaded: `spec/engine/fixtures/time.json` (`TimeCaseTests`, every case and variant). Settings a time case does not write take their defaults from `spec/settings/catalogue/time.json`.
- `EngineCaseTests` runs every `goal`, `streak`, `evaluate`, `series`, `today` and `panel` case and variant of every other manifest (a formula case without a tracker over an empty one), building each scenario's trackers and logs through `FileLoader` and `EntryLine`.
  The cases it does not compute yet wait in `engineCasesAheadOfCode`, each of which must exist and still fail.
  `DashboardCaseTests` reads `spec/format/fixtures/dashboards.json`: each case's folder loaded, and every panel of a dashboard that keeps them all resolved by `Panel`, raising exactly the codes the case expects that the format does not report.
  The cases it does not check yet wait in `dashboardCasesAheadOfCode`. `JudgementSettingsTests` holds the honouring tests the catalogue names for the three `judgement.*` keys the engine reads.
- `TimeTests` checks civil dates against Foundation's Gregorian calendar and, over two years, that every instant lies in its own day's window in zones with one-hour, 30-minute and no offset changes. `TimeSettingsTests` holds the honouring tests the settings catalogue names for the three `time.*` keys the engine reads.
- Named time zones, including one with a 30-minute daylight saving shift; never the machine's zone.

## Gotchas

- The logical day starts at `time.day_starts_at`, not at midnight, and each entry keeps the logical day of the heading it sits under.
- Foundation's `TimeZone` is used only inside `Zone`, built from a name; every call passes an instant, since `secondsFromGMT(for:)` defaults to the wall clock. Foundation's `Calendar` is never used: it turns Julian before 1582 and reads a locale.
- A day is not always 24 hours: take its length from `DayBoundary.window(of:)`, never by adding 86,400 seconds.

## When to update this file

- When the public API, the input port, a fixture manifest the tests load or a gotcha changes.
