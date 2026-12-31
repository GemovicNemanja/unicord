# Aggregation

How a value travels from rows to a bucket, and how partitions and universes take part. Every case is in `fixtures/aggregation.json`.

## Up the levels

A value moves rows → entry → day → bucket, with one reducer at each level: the path's `aggregate`, else its kind's default. At the day and bucket levels a reducer is applied through its roll-up:

| Reducer | Roll-up |
|---|---|
| `sum`, `min`, `max`, `any`, `all`, `first`, `last` | Itself |
| `count` | `sum` of the counts |
| `distinct`, `union` | Set union |
| `mean`, `weighted_mean`, `share` | Weighted by the number of values, or the weight, behind each value |
| `sd`, `var` | Pooled from each part's count, mean and sum of squares |
| `median`, `percentile`, `mode`, `union_duration` | Recomputed from the members the index keeps per day |

- **Pipelines.** A pipeline's `day` level reduces a day's values and its `period` level combines the days' values over a longer bucket or a goal's period; a level it does not name rolls up from the level below. `{day: max, period: sum}` takes each day's highest value and sums the days, so a week adds up seven daily highs; a day without a value adds nothing and stays missing. An entry holds one value, so an `entry` level changes nothing where it keeps that value as it is. A path the tracker's map does not name takes its field's own `aggregate`. Case: `split-aggregate`.
- **Weighting.** An aggregation pipeline's `weight` says what each value counts as at the day and bucket levels: `day`, the default at the bucket level, counts each day once; `entry` counts each entry once, so a day with three values weighs three times a day with one; a path or expression weights each value by it. It applies to the mean-like reducers and is ignored by the others. Case: `entry-weighting`.
- **A file's own units.** A value written in a unit the tracker defines, or `registry.md` defines, converts to the path's unit before it is reduced, as a built-in unit does; one that converts through no scope is left out and makes the day's value uncertain. Case: `goals.json`, `own-units-in-values-and-targets`.
- **Windowed counts.** `count(pred, n)` counts the days in the window where `pred` holds. Entries are counted with `count(each(entries)[pred])`. Case: `windowed-count-counts-days`.

## Days

- **Empty days.** A day without an eligible entry is `null` unless the tracker's `day.empty` is `zero`, whose default is [`defaults.md`](defaults.md)'s. With `zero`, closed days from the tracker's start are 0; an open today and future days are never filled. Case: `empty-day-defaults`.
- **Sessions across the rollover.** With `day.attribute_to: split`, a session's duration and every path of it reduced by `sum` or `count` are divided among the logical days it touches by active time, pauses removed, in exact millisecond shares, the last day taking the remainder. The session is present on every day it touches. Every other path stays on the day of the heading it sits under. Case: `split-session`.

## Partitions

- **The partition's name is bound** in every per-partition context (metrics, goal targets, schedule parameters, `now` metrics, rules) to the partition's value, and for a link to its item, read as of the judged day. It resolves in a bucket where the partition has no entry, and per-partition metrics run for every value that exists. In the `all` context it is `null`. Case: `partition-name-bound-without-entries`.
- **The `all` value** of a metric follows its `rollup`. `recompute`, the default, evaluates the formula once over the entries of every partition together. A reducer name reduces the per-partition results instead; a partition whose result is `null` is left out and counted in coverage, never read as 0. A metric that reads the partition's name and writes no `rollup` defaults to `sum` for numbers, `any` for booleans and `none` otherwise. Cases: `partition-name-bound-without-entries`, `all-value-of-a-partitioned-metric`.

## Universes and firsts

- **An archived item leaves a universe** from its archive date: periods that start after it count without it, earlier periods keep it, and its history stays. Case: `archived-item-leaves-universe`.
- **`distinct_ever(x[pred])`** counts the values whose first appearance among the entries that satisfy `pred` falls in the bucket, even when the value appeared earlier in entries that do not. Case: `archived-item-leaves-universe`.
