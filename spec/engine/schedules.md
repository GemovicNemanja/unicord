# Schedules, streaks and goal days

Which units are due, how entries meet slots, how long an unmet unit stays due, and how goals read whole days. Every case is in `fixtures/schedules.json`.

## Slots

A version with `at:` slots expects one entry per slot each due day. `window_minutes` is symmetric: a slot at 08:00 with a window of 60 is on time from 07:00 to 09:00.

1. Each entry goes to the unmatched slot whose window contains it; when two windows do, to the nearer slot time, and on a tie to the earlier slot. A slot takes at most one entry.
2. An entry in no window goes to the nearest unmatched slot of its logical day, as `early` or `late`. An entry with no slot left is extra.
3. A slot reads `onTime`, `early` or `late` once matched; `upcoming` before its window ends; `overdue` after its window ends while its day is open; `missed` once its day closes.

So a skipped first slot followed by an entry in the second slot's window leaves the first slot unmet. Case: `slots-matched-by-window`.

## Due windows and the overdue state

`due_window_days: n` means the same on every version:

| Family | Due | Overdue | Closes as missed |
|---|---|---|---|
| Fixed-day | The unit of due day `D`, through `D + n` | From `D + n + 1` | At the start of the version's first due day after `D + n` |
| Quota (`count: k, per: P`) | Unmet units, from the period's start | Once `n` days of the period have passed | When the period ends |
| Interval | From the last entry plus the interval | After the last entry plus the interval plus `n` | Never; an entry restarts the interval |

- Until a fixed-day unit closes, an entry on a day that is not due satisfies it; an entry on a due day satisfies that day first.
- Without the key, a fixed-day or quota unit has no overdue state and closes at the end of its day or period.
- `overdue` is a Today state, ordered first in the Today list, not only a reminder.
- For streaks and the consistency score a due or overdue unit is `awaiting` until it is satisfied or closes; `streak.grace_days` adds its days after that.

Cases: `due-window-fixed-day`, `due-window-quota`.

## Streak units

A unit is satisfied, bonus, skipped, excused, missed, transparent, open or awaiting (`PLAN.md` §6.7). Forgiveness runs in a fixed order, and only what the file writes: a missed unit is `forgiven` by `never_miss_twice` when the unit before it was satisfied, else `frozen` when a freeze is left in its period, else it breaks the run. Forgiven and frozen units keep the run and add nothing to it. The defaults are [`defaults.md`](defaults.md)'s. Case: `streak-defaults-without-forgiveness`.

- **The unit.** A fixed-day schedule's unit is a day and a calendar quota's is its period; a `streak.unit` that contradicts the schedule gives way to it. A tracker without a schedule takes the unit it writes, a day by default. With `threshold: goal:<name>`, the goal judges each unit, so its period is the unit's. Cases: `quota-streak-counts-weeks`, `weekly-streak-judged-by-a-week-goal`.
- **Units run** from the tracker's `created`, or its first entry when that is earlier, to the unit holding today. The open unit is satisfied once its threshold is met and otherwise `open`, so it never breaks the run.
- **Satisfied.** `any` is met by an eligible entry with a value above zero, a `done` or `partial` status, or no value at all; a day predicate, by a day of the unit on which it holds; `goal:<name>`, by the goal met for the unit's period. A quota's unit is met once that many of its days are satisfied.
- **Not due.** On a fixed-day schedule a day it does not name is `notDue`, or `bonus` when satisfied; neither adds to the run nor breaks it. The days of a version's `paused` range are `paused`. Before a schedule's or a goal's first version a unit is `beforeStart`, and a quota's or goal's first partial period is `notJudged` under `judgement.first_partial_period`. Cases: `weekdays-schedule-skips-days-not-due`, `paused-range-is-transparent`.
- **Skipped and excused.** A unit whose every day holds a `skipped` or `excused` entry and none that satisfies it is `skipped` or `excused`, and `streak.skip` and `streak.excused` count it: `pause` leaves it transparent, `extend` adds it to the run as a satisfied unit does, and `break` breaks the run. Inside a quota's unit such a day that pauses is not due, so the quota asks at most for the days left; one that extends counts as done, and one that breaks stays due. Cases: `streak-skip-pauses-by-default`, `quota-skipped-days-are-not-due`.
- **Runs.** A broken run is kept: the streak lists every run, the one alive today last, and `longest` is the longest of them. Case: `never-miss-twice-forgives-one-miss`.

## Goals that count days

- **`measure: days`** counts the days of the period that meet `days_meeting`: another goal of the tracker, met on that day, or a day predicate written `"= …"`. Without `days_meeting`, it counts days with an eligible entry whose status is not `failed`, `skipped`, `excused` or `na`. An open period counts its days so far. Cases: `days-meeting-names-a-goal`, `days-goal-counts-days-so-far`.
- **Day predicates** this version reads compare one path's value for the day with a literal: `"= <path> <op> <literal>"`, where `op` is `==`, `!=`, `>=`, `<=`, `>` or `<`, and the literal a number, a quantity in a unit that converts to the path's, `true` or `false`. A day without a value meets none.
- **All goals met.** A Today row's `goals_met` is true when every goal of the tracker is met for its current period, judged per partition value on a partitioned tracker. `reminders.skip_when: goal_met` reads it. Case: `all-goals-met-per-partition`.
