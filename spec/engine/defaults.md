# Defaults

Two kinds of default decide what the engine computes when nobody said otherwise: five rules the owner decided as a bundle, each kept as a setting, and the values a tracker file takes for keys it does not write.

## The five default rules

Each rule is a setting of `PLAN.md` §10.5 (its class, scopes and other values are `spec/settings`'s), and a key a tracker file writes beats it. Every case is in `fixtures/defaults.json`.

| Setting | Default | What the engine does by default | Case |
|---|---|---|---|
| `time.logical_day_zone` | `where_you_are` | The zone the device is in decides each tracker's today and the logical date a new entry is filed under. An entry keeps the logical day of its heading wherever and whenever it was written | `day-follows-current-zone` |
| `judgement.first_partial_period` | `not_judged` | A goal's first period, when its first version's `from` falls after that period's first day, shows its value and target but is `notJudged`: left out of completion rates, transparent for streaks, and no observation for the consistency score. With `judged`, it is judged like any other period | `first-partial-period-not-judged` |
| `judgement.backfills_in_streaks` | `count_marked` | A backfill satisfies its unit like any entry, and the streak lists the units a backfill satisfied as added later | `backfill-counts-marked` |
| `judgement.prorate_excused` | `at_least` | Excused days lower an `at_least` target of a period longer than a day: a count target becomes `ceil(T × (days − excused) / days)`, any other target `T × (days − excused) / days`, where `days` is the number of days in the period. `at_most` targets are never lowered. With `none`, no target is lowered | `excused-days-prorate` |
| `judgement.consistency_half_life` | `auto` | The half-life is `clamp(13 / sqrt(f), 7, 180)` days, where `f` is the expected satisfied units per day. A number of days fixes it, and a tracker's `consistency.half_life_days` beats the setting | `half-life-adapts` |

A **backfill** is an entry whose ID was minted after its heading's logical day had ended (`PLAN.md` §3.5).

What `judgement.backfills_in_streaks: ignore` changes is `spec/settings`'s to state; this area adds its case with that statement.

## Keys a tracker file does not write

These defaults are fixed in the engine, so two readers of the same files compute the same values. A file that wants another value writes the key.

| Key | Default | Case |
|---|---|---|
| `day.empty` | `zero` when the tracker's `polarity` is `limit` and its primary is reduced by `sum` or `count`; `missing` otherwise, scales, means, stocks and computed primaries included ([`aggregation.md`](aggregation.md)) | `aggregation.json`, `empty-day-defaults` |
| `streak.never_miss_twice` | `false` | `schedules.json`, `streak-defaults-without-forgiveness` |
| `streak.freezes` | No freezes | `schedules.json`, `streak-defaults-without-forgiveness` |
| `streak.grace_days` | `0`: a closed unit without a satisfying entry is missed at once | `schedules.json`, `streak-defaults-without-forgiveness` |
| `streak.unit` | The schedule's natural unit: a day for fixed-day schedules, the period for quotas, one interval for interval schedules | `schedules.json`, `due-window-fixed-day` |
| `schedule`, for streaks | A tracker with no schedule is due every day, so a day without a satisfying entry breaks its streak | `schedules.json`, `streak-defaults-without-forgiveness` |
