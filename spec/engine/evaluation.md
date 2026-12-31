# Formula evaluation

How the engine evaluates the expression language `spec/format` defines: numbers, missing values, what the functions return where readers could differ, time, scopes, and the order in which formulas run. Every case is in `fixtures/evaluation.json`.

## Numbers

Formulas compute as if in decimal, so what a person reads is what Unicord computes.

- A number written in a file or a formula is the decimal it spells. `+`, `-`, `*` and comparisons of such numbers are exact: `5.0 * 3.159` is 15.795 and `0.1 + 0.2 == 0.3` is true.
- A result that needs more digits (`/`, `sqrt`, `exp`, `ln`, `log10`, a non-integer power, interpolation, `ema` weights) is the exact result rounded to 15 significant digits.
- At every observable point a value is rounded to 15 significant digits: a comparison, `round`, `floor`, `ceil`, `mod`, a group, map or partition key, a value the index keeps, a judgement, display and every result.
- `round(x, digits)` and display round half away from zero: 3.125 is 3.13 at two places, and −2.5 is −3.
- An amount converted by a stored rate is rounded to its target currency's minor unit, half away from zero, once per entry; sums add the rounded amounts.

How the engine meets this, decimal arithmetic or binary floating point with compensated sums and rounding at the observable points, is the index spike's measurement (`PLAN.md` §13.6). Every case passes under either. Cases: `number-model-exact-decimals`, `rounding-half-away-from-zero`, `long-sum-of-decimals`, `converted-amounts-at-minor-unit`.

## Missing values

- Arithmetic with `null` gives `null`. Logic is three-valued: `null and false` is false, `null or true` is true, and `not null` is `null`. A comparison with `null` is `null`, except `x == null` and `x != null`, which test for a missing value.
- `if` takes the else branch when its condition is `null`. `case(x, v1, r1, …, else)` compares `x` with each arm by `==`, so a `null` arm matches a missing `x`, and a missing `x` with no `null` arm takes the else branch. A filter keeps only what is true.
- `count`, `distinct`, `distinct_days` and `distinct_ever` of nothing are 0; every other reducer of nothing is `null`, or 0 where `day.empty: zero` fills a closed day of the scope ([`aggregation.md`](aggregation.md)). `share` of nothing stays `null`: a fraction of no elements is no number.

Cases: `three-valued-logic`, `reducers-of-nothing`. A `valid` that is `null` passes ([`rules.md`](rules.md)).

## What functions return

| Function | Result | Case |
|---|---|---|
| `weekday(d)` | The ISO weekday, 1 for Monday to 7 for Sunday, whatever the week start | `weekday-and-calendar-numbers` |
| `month(d)`, `day_of_year(d)`, `hour(t)`, `minute(t)` | 1 to 12, 1 to 366, 0 to 23, 0 to 59 | `weekday-and-calendar-numbers` |
| `mod(a, b)` | Floored: the result has the sign of `b` | `floored-mod` |
| `between(x, lo, hi)` | Inclusive at both ends | `inclusive-bounds` |
| `bucket_end()` | The bucket's last day, a date | `inclusive-bounds` |
| `count`, `sum`, `share`, `last`, `median`, `distinct_days` | Over the elements the scope sees (Scopes). `count` counts those that hold a value, a predicate's when it is true; `share` is the fraction that are true, nulls left out; `last` is the last value in day and written order; `median` interpolates as `percentile(x, 50)`; `distinct_days` counts the days with an element that `count` counts | `reducers-at-now-and-in-a-bucket` |
| `share_of_options(x)` | The share of a choice's declared options that the union of `x` over the elements the scope sees holds, retired options left out; a multiple choice read as a path is that union ([`checklists.md`](checklists.md)) | `checklists.json`, `a-day-logged-in-two-entries` |
| `count_since`, `sum_since`, `cumsum(from:)` | Take a date, meaning from the start of that logical day, or an instant; the bound is inclusive, and they read through the scope's end | `inclusive-bounds`, `instants-and-days`, `reducers-at-now-and-in-a-bucket` |
| `datetime(d, clock)` | The instant the clock reads on logical day `d` in the log's zone; a clock before the rollover falls on the next calendar date, as a time field's does | `instants-and-days`, `datetime-on-a-logical-day` |
| `last_entry(@t)` | The matching entry's instant | `instants-and-days` |
| `sd`, `var` | The sample statistics (n − 1); one value gives `null` | `percentile-and-sample-statistics` |
| `sd(x, n)`, `sd(x, days: n)` | Each entry's value of `x`, or a metric's each day, over the last `n` days through the scope's last day; without a window, the scope's own days | `sample-deviation-over-a-window` |
| `rate(x, n)` | The least-squares slope per day of the day values over the last `n` days, a day without one left out; fewer than two give `null` | `rate-of-a-day-series` |
| `time_between(x, n)` | The median of the days between each of the last `n` days on which `x` holds, as a duration; fewer than two such days give `null` | `time-between-matching-days` |
| `percentile(x, p)` | `p` from 0 to 100; linear interpolation at rank `(p / 100) × (n − 1)`, counted from 0 | `percentile-and-sample-statistics` |
| `ema(x, …)` | Starts at the first observation; `ema(x, n)` uses alpha `2 / (n + 1)`, `tau: t` alpha `1 / t`, `half_life: h` alpha `1 − 2^(−1 / h)`. On a day without a value, `fill: 'hold'` repeats the last value as an observation, `'zero'` observes 0, and `'skip'`, the default, neither updates nor decays and is `null` that day, so a trend drawn from it breaks at the gap instead of joining across it | `ema-forms-and-fill`, `ema-breaks-at-gaps` |
| `date(x)`, `days_between(a, b)` | `date` reads the date a text spells, `null` when it spells none, and the calendar date of an instant in its zone; `days_between` counts the logical days from `a` to `b`, negative when `b` is earlier | `date-and-days-between` |
| `days_since(pred)` | The logical days from the last day at or before the evaluated one on which `pred`, read at the day level, holds; `days_since(@self)` from the last day with an entry; `null` when there is none | `days-since-the-last-matching-day` |
| `since(pred)` | The duration from the last entry `pred` holds for, read over the entry's names, to now, or to the day's last instant in a day metric. An entry without a time has no instant: when the last match has none, `since` and `last_entry` are uncertain | `since-the-last-matching-entry` |
| `clock(t)` | The time of day of an instant in its log's zone. In a day metric `last_entry` sees up to the day's end, so a day metric of the day's last match guards with `if` to stay `null` on a day without one | `time-of-day-of-the-last-match` |
| `eta(x, target, n)` | From the as-of value on the scope's last day, today or the bucket's last day that has begun, at `delta(x, n) / n` per day, the date rounded up to a whole day; that day once reached; `null` when the rate is zero or points away from the target, the window starts before the first value, or the date falls after 9999-12-31 | `eta-rounds-up`, `eta-at-now-and-in-a-bucket` |
| `lookup(c, x, field, by:, interp:)` | Below the first key, `null`. At or above the last key, `step` takes the last item and `linear` gives `null` | `lookup-outside-the-table` |

## What is computed

The engine evaluates `day`, `now` and period metrics, and the formulas of an `evaluate` call at those levels, the entry's computed fields, with the operators of the grammar but `in` and `contains`, `if`, `case`, `coalesce`, `is_missing`, `between`, `abs`, `floor`, `ceil`, `round`, `min` and `max` of two or more values, `mod`, `today`, `now`, `date`, `date_of`, `datetime`, `days_between`, `weekday`, `clock`, `hour`, `minute`, `days_since`, `since`, `last_entry`, `slot_state` and `slot_time` of `@self`, `ema`, `sd` of a name over the scope or a window of days, `rate`, `time_between` and `eta`; and at the day, period and `now` levels `count`, `sum`, `share`, `last`, `median` and `distinct_days` of one argument, a path, a predicate over the entry's values, a day metric, `each(entries)` or a path of it, `count_since` and `sum_since` of the same, and `share_of_options` of a choice path. A `multiple` choice read as a path is the list of the options it holds ([`checklists.md`](checklists.md)). A quantity is added to or compared with another after conversion, and multiplied or divided only by a plain number. A name reads the day's value of a path by its reducer, or another metric; inside a predicate over entries, the entry's value. In a period metric a name reads the bucket's value by its reducer, and a window ends on the bucket's last day that has begun. Inside a computed field, `entry.start`, `entry.end` and `entry.dur` read the entry's span, and `it.date` is the day of the element in scope. Any other function or form of one, a reducer's window, another tracker and a path read at the `now` level outside a reducer are uncertain: no value is shown, and none is guessed. The cases of the rest wait in `UnicordEngine`'s list of cases ahead of the code.

## Time

- **A time field is an instant.** On a timed entry it is the instant of that clock nearest the entry's span; on an untimed entry it is that clock on the entry's logical day, after the rollover, so a clock before the rollover falls on the next calendar date. `hour` and `minute` read its clock. Case: `time-field-on-untimed-and-timed-entries`.
- **The zone of `date`, `hour` and `minute`** is the offset written with the value when it has one, else the `tz` of the log file the value came from; never the device's zone. Case: `zone-of-date-and-hour`.

## Scopes

- **A `now` metric** reads the lifetime up to the current instant: its reducers and `each(entries)` see every entry from the tracker's first up to now, and no entry dated later. A `now` metric that declares `period:` reads the current bucket of that period up to now. Case: `now-metric-sees-up-to-the-instant`.
- **What a reducer reads.** At the day, period and `now` levels a reducer reads one element per entry its scope sees, the argument read on that entry: a day's entries, a bucket's with its future-dated ones, or those up to now. An argument that names a day metric reads one element per day instead, from the scope's first day through its last that has begun. `count_since` and `sum_since` read from their bound through the scope's end, so they never see past now. Case: `reducers-at-now-and-in-a-bucket`.
- **A future-dated entry** counts in the bucket of its date, so an open bucket holds entries planned after today. Everything anchored at now stops at the current instant: `now` metrics, `since`, `days_since`, `last_entry`, `count_since` and `sum_since`. Day metrics and day judgements run only up to today; a future day's bucket is `future`. Case: `future-dated-entries-count-in-their-bucket`.

## Evaluation order

1. Item computed fields first, once per item revision.
2. Per entry, one dependency graph of its computed fields, its rows' computed fields at every level and the item values they read, in topological order. A cycle is refused when the definition is written.
3. Formulas that read the tracker's history (`prev()`, `next()`, `each(entries)`, `recent()`) run in one pass per partition, over entries in (instant, ID) order.
4. Day metrics in day order, then period metrics per bucket, per partition and for the `all` value ([`aggregation.md`](aggregation.md)).
5. Rules last: they read computed fields, metrics and goal state, and nothing reads a rule ([`rules.md`](rules.md)).

- **`prev()` chains** are allowed, a field reading its own previous value included; `prev()` of the first entry is `null`. A backfill or an edit invalidates that entry and every later entry of the same tracker and partition. Case: `prev-chain-and-backfill`.
- **`next()`** reads the following entry and is `null` on the last one; it may read stored fields and computed fields that use neither `prev()` nor `next()`. A new or changed entry re-evaluates its predecessor. Case: `next-reads-the-following-entry`.
- **`scan(c, init, step)`** over a day series in a day metric is the running state on each day; the engine carries it from day to day and a backfill invalidates the days after it. Case: `scan-carries-state-per-day`.
