# Schedules, streaks and goal days

Which units are due, how entries meet slots, how long an unmet unit stays due, what Today shows, and how goals read whole days. Every case is in `fixtures/schedules.json`.

## Due days and intervals

- **Fixed days.** `daily: true` is due every day, `weekdays` on the days it names, `every_days: n` on the version's `from` and every `n`th day after it, and `due` on each day its predicate holds, `d` bound to that day; a predicate that is `false` or `null` is not due. A day of the version's `paused` is not due. Cases: `every-days-from-the-version-start`, `due-predicate-on-and-off`.
- **Intervals.** `after_last_days: n`, and `after_last` written in whole days (`"7d"`), fall due `n` logical days after the day of the last satisfying entry. `after_last` with hours, minutes or seconds (`"3h"`) falls due at that entry's instant plus the duration, on the logical day holding that instant. Before the first satisfying entry the version is due from its `from`, and an entry before it falls due restarts it. Cases: `after-last-days-due-and-overdue`, `after-last-hours-due-at-an-instant`.

## Slots

A version with `at:` slots expects one entry per slot each due day. `window_minutes` is symmetric: a slot at 08:00 with a window of 60 is on time from 07:00 to 09:00.

1. Each entry goes to the unmatched slot whose window contains it; when two windows do, to the nearer slot time, and on a tie to the earlier slot. A slot takes at most one entry.
2. An entry in no window goes to the nearest unmatched slot of its logical day, as `early` or `late`, once every entry in a window has its slot. An entry inside a window whose slot is taken, and an entry with no slot left, is extra.
3. A slot reads `onTime`, `early` or `late` once matched; `upcoming` until its window ends; `overdue` after its window ends while its day is open; `missed` once its day closes.

Entries are matched in time order. Only an entry that satisfies a unit (Streak units, `any`) takes a slot, so a `skipped` entry takes none. So a skipped first slot followed by an entry in the second slot's window leaves the first slot unmet. Cases: `slots-matched-by-window`, `slot-states-in-today-order`.

- **The slot's instant** is its clock on its logical day: with the day starting at 04:00, a 02:30 slot falls after midnight. A slot inside a spring gap moves to the first instant after the gap, and one inside an autumn overlap takes the earlier instant.
- **Today.** On a due day each slot is a Today row with its clock and its own state: an `upcoming` slot ranks as due, an `overdue` one as overdue and a matched one as done, and rows of one state go in clock order. A day not due has no slot rows.
- **Formulas.** `slot_state(@self, d, i)` is the state of day `d`'s `i`th slot in clock order, counted from 1, as one of the six words above, and `slot_time(@self, d, i)` its instant. Both are null for a slot the day does not have, as on a day not due. Case: `slot-state-and-time-read-in-formulas`.
- **Times a day.** A day goal with `measure: entries` counts the day's entries, so two of three slots taken reads 2 of 3 while the day is open. Case: `times-a-day-counted-by-entries`.

## Due windows and the overdue state

`due_window_days: n` means the same on every version:

| Family | Due | Overdue | Closes as missed |
|---|---|---|---|
| Fixed-day | The unit of due day `D`, through `D + n` | From `D + n + 1` | At the start of the version's first due day after `D + n` |
| Quota (`count: k, per: P`) | Unmet units, from the period's start | Once `n` days of the period have passed | When the period ends |
| Interval | From its due point | From its due day `D` plus `n` plus 1, `n` being 0 without the key | Never; an entry restarts the interval |

- Until a fixed-day unit closes, an entry on a day that is not due satisfies it, the oldest open unit first; an entry on a due day satisfies that day first.
- Without the key, a fixed-day or quota unit has no overdue state and closes at the end of its day or period.
- `overdue` is a Today state, ordered first in the Today list, not only a reminder.
- For streaks and the consistency score a due or overdue fixed-day or quota unit is `awaiting` until it is satisfied or closes; `streak.grace_days` adds its days after that. An interval's are under Streak units.

Cases: `due-window-fixed-day`, `due-window-quota`, `due-predicate-on-and-off`.

## Today states

A tracker's Today rows are its units due, overdue, due soon or done today, in that order, and within a state in the order of their units. Each names its unit's first day: the due day of a fixed-day unit or an interval, the first day of a quota's period.

- **`due` and `overdue`** as the due windows say. A fixed-day unit due today and not satisfied is `due`, as is a quota not yet met.
- **`dueSoon`**: an interval falling due in the next 2 days, or later today at an instant.
- **`done`**: a unit an entry of today satisfied, or a quota met in its period, with the entry that satisfied or met it.
- A tracker without a schedule has no due rows, nor has one on a day with nothing due, open or done.

Cases: `due-window-fixed-day`, `due-window-quota`, `after-last-days-due-and-overdue`, `after-last-hours-due-at-an-instant`.

## Streak units

A unit is satisfied, bonus, skipped, excused, missed, transparent, open or awaiting (`PLAN.md` §6.7). Forgiveness runs in a fixed order, and only what the file writes: a missed unit is `forgiven` by `never_miss_twice` when the unit before it was satisfied, else `frozen` when a freeze is left in its period, else it breaks the run. Forgiven and frozen units keep the run and add nothing to it. The defaults are [`defaults.md`](defaults.md)'s. Cases: `streak-defaults-without-forgiveness`, `freeze-keeps-the-run`.

- **The unit.** A fixed-day schedule's unit is a day, a calendar quota's is its period and an interval's is one interval; a `streak.unit` that contradicts the schedule gives way to it. A tracker without a schedule takes the unit it writes, a day by default. With `threshold: goal:<name>`, the goal judges each unit, so its period is the unit's. Cases: `quota-streak-counts-weeks`, `weekly-streak-judged-by-a-week-goal`.
- **Units run** from the tracker's `created`, or its first entry when that is earlier, to the unit holding today. The open unit is satisfied once its threshold is met and otherwise `open`, so it never breaks the run.
- **Satisfied.** `any` is met by an eligible entry with a value above zero, a `done` or `partial` status, or no value at all; a day predicate, by a day of the unit on which it holds; `goal:<name>`, by the goal met for the unit's period. A quota's unit is met once that many of its days are satisfied.
- **Not due.** On a fixed-day schedule a day it does not name is `notDue`, or `bonus` when satisfied; neither adds to the run nor breaks it. The days of a version's `paused` range are `paused`. Before a schedule's or a goal's first version a unit is `beforeStart`, and a quota's or goal's first partial period is `notJudged` under `judgement.first_partial_period`. Cases: `weekdays-schedule-skips-days-not-due`, `paused-range-is-transparent`.
- **Skipped and excused.** A unit whose every day holds a `skipped` or `excused` entry and none that satisfies it is `skipped` or `excused`, and `streak.skip` and `streak.excused` count it: `pause` leaves it transparent, `extend` adds it to the run as a satisfied unit does, and `break` breaks the run. Inside a quota's unit such a day that pauses is not due, so the quota asks at most for the days left; one that extends counts as done, and one that breaks stays due. Cases: `streak-skip-pauses-by-default`, `quota-skipped-days-are-not-due`.
- **Intervals.** An interval unit runs from the day after the satisfying entry that began it, or from the version's `from`, to the day of the next satisfying entry. It is satisfied when that entry comes by its due day plus `n` plus `streak.grace_days`, else missed. The unit holding today is open through its due day plus `n`, then `awaiting` for `grace_days`, then missed. A streak over a sub-day interval or an interval version with `paused` is not computed. Case: `after-last-days-due-and-overdue`.
- **Freezes.** `freezes: {count, per}` gives each calendar `week`, `month` or `year` `count` freezes. A missed unit spends one of the period holding its first day, under the tracker's week and year start, else the settings', and is `frozen`. A freeze is spent only while a run is alive, so a miss before the first satisfied unit spends none, and freezes left over do not carry into the next period. A streak with `freezes: {earned_every}` is not computed. Case: `freeze-keeps-the-run`.
- **Grace days.** A closed unit without a satisfying entry is `awaiting` for `grace_days` days after its last open day, and then missed; only then does forgiveness run. A backfill inside them satisfies the unit as any backfill does: counted and marked added later under `judgement.backfills_in_streaks: count_marked`, left out under `ignore`. Case: `grace-days-take-a-backfill`.
- **Runs.** A broken run is kept: the streak lists every run, the one alive today last, and `longest` is the longest of them. Cases: `never-miss-twice-forgives-one-miss`, `freeze-keeps-the-run`.

## Goals that count days

- **`measure: days`** counts the days of the period that meet `days_meeting`: another goal of the tracker, met on that day, or a day predicate written `"= …"`. Without `days_meeting`, it counts days with an eligible entry whose status is not `failed`, `skipped`, `excused` or `na`. An open period counts its days so far. Cases: `days-meeting-names-a-goal`, `days-goal-counts-days-so-far`.
- **Day predicates** this version reads compare one path's value for the day with a literal: `"= <path> <op> <literal>"`, where `op` is `==`, `!=`, `>=`, `<=`, `>` or `<`, and the literal a number, a quantity in a unit that converts to the path's, `true` or `false`. A day without a value meets none.
- **All goals met.** A Today row's `goals_met` is true when every goal of the tracker is met for its current period, judged per partition value on a partitioned tracker. `reminders.skip_when: goal_met` reads it. Case: `all-goals-met-per-partition`.
