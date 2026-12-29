# Judgement keys

The keys that say how a tracker's history is judged: goals, schedules, streaks, the consistency score, records, effects and rules. Their shapes are in `$defs` of [tracker.schema.json](tracker.schema.json); this page states the rules that relate their members. What each judgement computes is the engine's (`spec/engine`), and which edits of a started goal or schedule are protected is `PLAN.md` §7.6's.

## Goals

`goals` maps a goal's name, a slug, to its versions. A tracker holds at most `goals_per_tracker` goals and a goal `versions_per_goal` versions ([limits.json](limits.json)).

- **Versions** are listed in ascending order of `from`, each one complete on its own: a version never inherits from the one before. Out of order is `goal_versions_unordered`, whose safe fix sorts them.
- **Exactly one comparator:** `at_least`, `at_most`, `exactly` or `between: [low, high]`. A target is a number in the judged value's unit, a quoted quantity or duration (`"2h"`, `"-0.5 kg"`), or an expression written `"= <expression>"`, evaluated per period.
- **`measure`** is `value` (the default), `entries`, `days`, `distinct`, `slope` or `min_gap`. `field` names the path, computed field or metric judged, `expr` an expression judged instead, `value_of` an expression for a stock's value, `where` a predicate and `for` the partition values judged.
- **Keys that belong to one form**, each `goal_key_invalid` elsewhere, the key left out: `universe` (a collection, or an `items()` expression) with `distinct`; `days_meeting` (another goal's name, or `"= <day predicate>"`) with `days`; `per` with `slope`; `warn_at` (a fraction above 0, at most 1) with `at_most` or `between`; `scope: pooled` on a partitioned tracker.
- **`period`** (default `day`) is `day`, `week`, `month`, `quarter`, `year`, `lifetime`, or `{every_days, anchor}` for periods of that many days from the anchor date. `week_start` and `year_start` beat the tracker's for this goal.
- **Pace and credit.** `by` with `start_value` draws a line to the target by a date; `partial_credit` lets a period short of its target count in part; `note` says why a version was written.
- **Reserved:** `variants`, `baseline` and `slots` ([reserved.json](reserved.json)).

## Schedules

`schedule` lists versions, each in force from its `from`. Versions with `for` apply to those partition values; versions without apply to the rest.

- **Exactly one frequency** per version: `daily: true`, `weekdays`, `count` with `per: week | month`, `every_days`, `after_last` (a duration, `"3h"`, `"30d"`), `after_last_days` (its whole-day form), `due` (a predicate over the day `d`) or `on_each`. None, more than one, or `per` without `count` is `schedule_invalid`, and the version is left out.
- **Parameters** `count`, `every_days`, `after_last` and `after_last_days` may be written `"= <expression>"`, evaluated per partition with the partition's item bound.
- **Modifiers on every version:** `at` (slot clocks) with `window_minutes`; `for`; `due_window_days`; `optional`; `paused` (date ranges, inclusive); `satisfied` (the predicate a unit is done by); `while` (a predicate over `d`, and at a slot also over `t`, its instant); `lead` (a duration before a due day); `open_while` (a predicate over `d` keeping a missed unit open). `or_usage: {path, every}` joins an interval version only: due also once the stock-like path has grown by `every` since the last entry.
- **`on_each: {of, date, open_while, label}`** makes a due occurrence of every element of the collection `of` whose path `date` is set, labelled by `label`, whose holes read the element. Its `open_while` is written over the element.
- **Reserved:** `rolling_days`.

## Streaks and consistency

- **`streak`**: `enabled` (default `false`); `unit` (`day`, `week` or `month`; one that contradicts the schedule is `streak_unit_mismatch` and the schedule's unit is used); `threshold`, the predicate a unit is satisfied by: `any`, `goal:<name>` or `"= <predicate>"`; `skip` and `excused`, how skipped and excused units count (`pause`, `extend` or `break`); `freezes`, `{count, per}` or `{earned_every}`; `grace_days`; `never_miss_twice`. What a file does not write takes the engine's defaults.
- **`consistency.half_life_days`** is `auto` or a number of days, beating the setting `judgement.consistency_half_life`.
- **`excusable`** says whether effects may excuse this tracker's units.

## Records

`records` lists the bests a tracker keeps, at most `records_per_tracker`. Without it the tracker keeps the best day of its primary.

- Each names its path `of`, `best: max | min`, and optionally `group_by` (one record per group), `where`, `level` (`row`, `entry`, `day`, `week` or `month`; default `day`), `label` and `include_estimated`.
- **`for_each`** maps one parameter name to its values, at most `values_per_record`, and may hold a `where` over it: one record per value, as for every count of repetitions or every distance. Its `label` may hold `{name}`.

## Effects

`effects` lets this tracker's entries act on other trackers. `kind`, `until` and `scope` name this tracker's paths: the entry's kind of effect, the date it lasts until, and the trackers it applies to (none: every tracker). `map` maps each value of `kind` to one or a list of `mark`, `segment`, `exclude` and `excuse`. `max_backdate_days` (default 14) bounds how far before its writing an effect may start. What each effect does is the engine's.

## Rules

A rule says what happens when a predicate becomes true: `notify`, `warn`, `refuse` or `stop`. A tracker holds at most `rules_per_tracker`, its `alerts` included, and a child's `rules` run per row.

| Key | Meaning |
|---|---|
| `id` | A slug unique in the tracker among rules and alerts, and never reused |
| `on` | `entry`, `day` or `now`: the scope `when` is evaluated in. Default `entry` when `then` holds `warn`, `refuse` or `stop`, else `now`. Written quoted, `"on"`, since the strict YAML profile refuses a plain `on` ([yaml.md](yaml.md)) |
| `when` | A predicate; `null` is not true |
| `then` | One effect or a list of them |
| `say` | The text, with holes; without it, the predicate in words |
| `per` | `partition` (the default on a partitioned tracker) or `all` |
| `for_each` | One parameter name mapped to at most `instances_per_rule` values: one rule instance per value |
| `after`, `unless` | Notify only if `when` still holds after the duration, and not if `unless` becomes true within it |
| `repeat` | `never` (the default), `daily` or a duration: notify again while `when` stays true |
| `urgent` | Notify within quiet hours |

- **Where effects apply.** `warn` and `refuse` need `"on": entry`; `stop` needs `"on": entry` or `now` on a session tracker; a rule on a child may only `warn` or `refuse`. Anything else is `rule_effect_invalid`, and the rule is left out.
- **Sugar, one model.** `valid: "<p>"` is a rule `{"on": entry, when: "not (<p>)", then: refuse}`, so a `null` `valid` passes. `alerts` are rules whose `then` is `notify`. A goal's `warn_at` and a schedule's `lead` are notify rules on the goal's value and the next due day.
- **What hand-written lines get.** A managed write that a `refuse` rule or `valid` fails writes nothing; a hand-written line is kept, counted and reported as `rule_refused`, and one a `warn` rule meets as `rule_warning`. How rules are evaluated, edge-triggered and per partition, is the engine's (`spec/engine`, rules).
- **Reserved:** `to`.
