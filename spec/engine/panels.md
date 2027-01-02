# Panels

What the engine computes for one panel of a dashboard ([`spec/format/dashboard.md`](../format/dashboard.md) says what a panel may write): the days it covers, its buckets, the whole span as one value, the goal it draws and its pace, a trend, a comparison, groups, the series of a chart of several, and the numbers its one summary sentence states. Every value comes from the entries; a chart draws what it is given and computes nothing a person reads.

## Resolution

- **Chart.** The panel's `chart`, else the tracker's `view.chart`, else the default for the primary: `strip` for a check, `line` for a scale, a stock or a mean, `bars` for an amount that adds up, `number` for anything else. A chart this version does not draw is drawn as `number` with `chart_unsupported`.
- **Span.** The panel's `period`, else the dashboard's, else `view.period`, else `month` for `bars` and `line` and `day` for the rest. A period is the one holding today, `lifetime` runs from the tracker's start to today, `{rolling: <n>d}` is the `n` days ending today, `{from, to}` its two dates, and `{every_days, anchor}` the cycle holding today. `window: n` takes `n` such spans ending with that one.
- **Bucket.** The panel's `bucket`; without one, `number`, `progress` and `ring` draw the whole span as one value, and the other charts take days for a span up to 92 days, weeks up to a year and months past it. A bucket keeps its whole span where the span cuts it, so a week may begin before the span.
- **Calendar.** The panel's `week_start` and `year_start`, else the tracker's, else the settings'.

## Values

- **A day's value** reduces the entries the panel keeps (`where`, and a group's value) by the stat, else the path's reducer, as [`aggregation.md`](aggregation.md) reduces a day: missing is null, a closed day of a tracker with `day.empty: zero` is zero, and an open today is never filled. A day metric's value is the metric on that day.
- **A bucket's value** rolls its days up as the reducer rolls up, or as a pipeline's `period` level combines them ([`aggregation.md`](aggregation.md)): sums and counts add, a mean is day-weighted, `last` and a stock take the latest, `any` counts the days done, and `distinct_days` counts the days with a kept entry. A metric takes its latest day. A future-dated entry counts in the bucket of its date. A bucket where any day is uncertain is uncertain and has no value.
- **Coverage** is the bucket's days with a kept entry, against the days it counts: from the tracker's start, today only once it has data ([`time.md`](time.md)). A day filled with zero has no entry.
- **The whole span** is one bucket over the span, with its coverage.
- **A metric path's number** is a day metric's value today, a `now` metric's value now, or a period metric's value over the span, and each bucket's a period metric's over the bucket, never rolled up from its days. A value that is not a number, such as a time of day, has no number to chart and is shown as the metric's own value.

## Goals

- **Judgement per bucket.** When the panel's `goal` judges periods as long as its bucket, each bucket carries that period's state as [`goals.md`](goals.md) judges it.
- **Today's period.** The goal's period holding today, judged so far, gives `progress` and `ring` their value, target and what is left.
- **The line.** The goal's comparator in force today is drawn over the buckets only when the goal judges the panel's own path by its value, and the panel draws either the path's own reducer or the whole span.

## Series

A panel with `series`, or with `trackers` on `line` or `bars`, draws two to four values on one chart ([`spec/format/dashboard.md`](../format/dashboard.md#series)), each a series over the panel's buckets.

- **The shared days.** The span and the buckets are the panel's tracker's, or, for a panel that names none, its first series' tracker's, whose `view` it also takes. Each series reads its own tracker over those days, with that tracker's start, today and coverage, so a day missing from one series is a gap in it alone.
- **What each reads.** A series' path, `stat` and `trend` are its own, else the panel's; its entries meet both its `where` and the panel's. `trackers` gives each tracker one series of the panel's keys. A series of a partitioned tracker reads its partitions together.
- **Scales.** Each series takes the scale it names, else, in the order written, the scale already holding its dimension, else `left` while `left` holds none, else `right`. A duration is in time, a count of entries or of days and a metric have no unit, and a unit the registry does not know is a dimension of its own. A scale holding two dimensions is `panel_axis_mismatch`, and nothing is drawn.
- **Each series' numbers** are a panel's: each bucket with its value, coverage and mark, the whole span, its trend, its comparison when the panel's `compare` asks for one, and its summary. The goal's judgement per bucket and its line belong to the series it judges.
- **Problems.** A tracker a series names that is not given is `link_unresolved`, and nothing is drawn. These are `panel_invalid`: a path a series' tracker does not hold, and a panel of series that also names `trackers`, `tag` or `formula`, is grouped, draws a chart other than `line` and `bars`, or has a goal that judges none of its series.

## Pace

`show: [pace]` on `progress` and `ring` gives where the goal's period holding today should be by now (`PLAN.md` §6.5): the target in force times the share of the period that has passed, so at the period's end it is the whole target. With it comes the value so far less that pace, and none while the period has no value. Pace is given for a calendar period other than `lifetime` whose value adds up: entries, days or distinct values counted, or a value reduced by `sum`, `count` or `union_duration`, and never a stock; a range target has none.

- **A day** passes by the clock: its share is the time from the start of today's logical day to now, over the day's whole window, to the next day start ([`time.md`](time.md), The logical day). The window starts at the day start, the rollover that cuts today: its log's, else the tracker's `day.rollover`, else `time.day_starts_at`. At 14:00 on a day starting at 00:00 the pace is 14 of 24 hours of the target, and on one starting at 04:00, the setting's default, 10 of 24. It counts real time, so on a day of 23 or 25 hours, where the clocks change, the share is of those hours, and the pace still reaches the whole target as the next day starts. Cases: `pace-of-a-day`, `pace-of-a-day-across-a-clock-change`, `pace-of-a-day-with-a-later-start`.
- **A longer period** passes by whole days: its share is its days elapsed, today counted in full, over its days. It moves once a day, at the day start, and stays put through the day: a longer goal is reached over its days, a share of today's hours would only move a week's pace by up to a seventh of its target in a day, and counting today in full says what is due by the end of today. Case: `pace-on-a-ring`.
- **Which side.** The difference is above zero when the value is past the pace line. For `at_least` and `exactly` that is ahead of the pace, and below zero behind it. For `at_most` the pace is a ceiling, the most the period should hold by now: above zero is over it, and at or below zero within it. A limit that tapers paces the limit its period is judged by ([`goals.md`](goals.md), Limits that taper). Case: `pace-of-a-day`, variant `a-limit-is-a-ceiling`.

## Marks

A one-day bucket is marked by the precedence of `PLAN.md` §6.4: a satisfying entry is `done`, or `partial` when its status says so; else `excused`, `skipped`, `na`, then `failed`; an entry that satisfies nothing is `missed`. A day without a kept entry has no mark.

## Trends, comparisons and groups

- **Which trend.** The panel's `trend`, else `view.trend` when the panel draws the primary: the view charts the primary, so a panel of another path takes no trend from it.
- **`sma:<n>`** at a bucket with a value is the mean of the values among the last `n` buckets, once at least half of them hold one. **`ema:<n>`** steps toward each value by `2 / (n + 1)` and waits over gaps. A day-metric path draws the metric on each bucket's last day that has begun. A bucket without a value of its own has no trend point.
- **`compare`** gives each bucket's value over the same days `previous_period` back (the span's length earlier) or a year back by the calendar; an open bucket compares only the days it has elapsed.
- **`group_by`** a field splits the buckets by its values, an entry without it in `(none)`, largest total first. A panel of a partitioned tracker is grouped by its partition unless `group_by: none`.

## Query panels

A panel with `source: entries` or `source: days` is a query over its span, drawn as `table` unless its `chart` says otherwise, with no buckets.

- **Elements.** `entries` are the entries of the span's days, from the tracker's start, that `where` keeps. `days` are the span's days from the tracker's start through today, today only once it has an entry.
- **Groups.** `group_by` a path takes each element's value of it, each member of a `multiple` choice; `{expr: "entry.tags"}` each of the entry's tags, without its intensity; any other `{expr}` its value, with `it.date` the element's day. An element without a value is in `(none)`. A partitioned tracker is grouped by its partition unless `group_by: none`. When an element can fall in several groups the result says so, `multi`, since its groups do not add up to the whole.
- **Each group** carries its size, the elements it holds, so a split always shows how many entries or days stand behind each value.
- **Columns** each take a stat of a path over a group's elements: `count` counts the values, a check's only where it holds; `distinct_days` the days with a value; `sum`, `mean`, `min` and `max` the numbers, none for a group without one.
- **Order.** `sort` orders by its columns, missing values last and ties as the groups first appear; without it, groups whose values are all numbers go in their order and others by size, most first. `(none)` is always last. `limit` keeps the first, and past `groups_per_result` the rest are cut and the result says so.

## Records

A panel with `stat: records` lists the tracker's records over its span, from the tracker's start through today, drawn only as `table`, with no buckets.

- **Declared records** come first, in the order the tracker writes them (`spec/format/judgement.md`, Records). `level: entry` takes each kept entry's value of `of`, one record per value of `group_by`, the groups as they first appear. `day`, `week` and `month` take each calendar bucket's value of `of` and allow no `group_by`. `best` says whether the highest or the lowest wins.
- **The best day** of the primary follows its `direction`, else the tracker's `polarity`: the highest day for `build`, the lowest for `limit`, and none for `neutral` or a check.
- **The longest streak** is the tracker's longest run, in its streak's unit, when it keeps a streak. A streak of intervals has no record, since its units are intervals rather than days ([schedules.md](schedules.md), Streak units).
- **The longest gap** is the longest run of days without an entry after the first day with one. A gap that reaches yesterday while today has none is open, as it may still grow.
- Ties keep the earlier record. A day whose value is uncertain sets none. A record nothing has set yet has no value.
- **Not computed:** a record at `level: row`, with `for_each`, of a path the tracker does not hold, or with a value this reader cannot read. It is listed as not computed, never with a value.

## The summary

Over the closed buckets from the tracker's start: how many there are, how many hold a value and their mean, the highest, and how many the goal met of those it judged met or missed; and the first and last bucket with a value, open ones included. The app writes the one sentence from these numbers.

## What is not computed

A query with another `source`, `having`, a column with `expr` or `rank`, or a stat this section does not list; a `tag` or a `formula` as the source, `trackers` on a chart other than `line` and `bars`, `stat: streak` or `records` with series, a nested path, a stat other than the reducers and `distinct_days` (`streak` gives the tracker's streak, `records` its records), `table` without a query or records, records on another chart, `ahead` and `marks` are not computed: such a panel draws nothing, and nothing is guessed.
