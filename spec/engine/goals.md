# Goals

How a goal judges its periods (`PLAN.md` §6.5): which version judges a period, what a period still open says, the credit, targets written in a file's own units, and limits that taper. Every case is in `fixtures/goals.json`, except the first partial period's, which is [`defaults.md`](defaults.md)'s, `measure: days`, which is [`schedules.md`](schedules.md)'s, and partial credit on a day metric, which is [`checklists.md`](checklists.md)'s.

## Periods and versions

- **The version in force on a period's first day** judges it. A period that holds the goal's first `from` is its first partial period, judged by that version under `judgement.first_partial_period`: once it closes it is `notJudged` by default, showing its value and target. A period that ends before the first `from` is `beforeStart`.
- **An open period** runs from its first day to today and is judged so far: an `at_least` goal is `met` once reached and otherwise `open`; any other comparator is `open` until the period closes and `missed` at once past its bound. Today is never filled, so a period without a value so far has none.

## What is left

Each period carries `remaining`, what is left before its target:

| Comparator | `remaining` |
|---|---|
| `at_least` | The target less the value, never below 0 |
| `at_most`, `exactly` | The target less the value, below 0 once the value is past it |
| `between` | None |

A period without a value so far leaves the whole target, which is what an open `at_most` period counts down from ("242 mg left, so far"). Cases: `at-most-counts-down-so-far`, `at-least-says-what-is-left`.

## Credit

Credit is always in [0, 1]: `min(1, x / T)` for `at_least`; 1 or `T / x` for `at_most`, and 0 when `T = 0` and `x > 0`; 1 inside a `between` range and the smaller-over-larger ratio of the value and the nearer bound outside it; `min(x, T) / max(x, T)` for `exactly`. A period without a value earns none. With `partial_credit: true`, a closed period whose credit is above 0 and below 1 is `partial`; without it, it is `missed`. A goal whose `field` names a day metric is judged by the metric's value on each day ([`checklists.md`](checklists.md)). Cases: `at-most-counts-down-so-far`, `at-least-says-what-is-left`, and `checklists.json`, `a-day-partly-done`.

## Targets in a file's own units

A quoted target (`at_least: "8 glass"`) converts to the judged value's unit through the same scopes as values: the tracker's own `units`, then `registry.md`'s, then the built-in units. A target whose unit converts through none of them leaves the period `uncertain`. Case: `own-units-in-values-and-targets`.

## Limits that taper

An `at_most` goal with `by` and `start_value`, of any period but `lifetime`, judges each period by its pace line: the straight line from `start_value` on the version's `from` to the target on `by`, read on the period's last day, and the target from `by` on. A quoted start converts as a target does.

- **Counts.** The limit on entries, days, values or a count field is the whole number at or below the line, which judges every whole count as the line does.
- **What follows the limit.** `remaining`, the credit, a streak on the goal and a `days_meeting` count of it judge by the period's limit.
- **What keeps its target.** A `lifetime` goal keeps its one target, and a goal without `start_value` is judged by its target. A start written as an expression leaves the period `uncertain`.

Case: `a-limit-tapers-by-its-pace`.

## Days met in a week

A goal judged day by day also gives the days of the week holding today it met, and the days of that week judged so far: each closed day from the goal's first, met or missed, and today once met. Days before the goal starts, today while still open and later days are not judged. Case: `days-met-in-a-week`.
