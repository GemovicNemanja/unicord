# Requests to the format and the index

While the engine was designed, it asked the file format for ten additions (F-1 to F-10) and the index for five (I-1 to I-5). Each is settled here with a one-line verdict and where its outcome lives. An accepted request is part of the contract named; a rejected one is not built, and what replaces it is named.

## The file format

| # | Request | Verdict |
|---|---|---|
| F-1 | Tracker `day.empty: missing \| zero` | **Accepted**, with the default narrowed: `zero` only for a `limit` tracker whose primary is reduced by `sum` or `count`, `missing` otherwise ([`defaults.md`](defaults.md); `PLAN.md` §3.4) |
| F-2 | Binary `+` and `-` need spaces; filters after a tracker reference (`slug[field=value]`, `slug[#tag]`); quantity literals without the space (`8h`) | **Accepted in part:** binary `+` and `-` need spaces. **Rejected:** `[...]` after `@slug` selects a partition, and another tracker's entries are filtered as `entries(@slug)[pred]`; a quantity literal in a formula keeps its space (`8 h`), the compact forms belong to lines and YAML values (`PLAN.md` §4.5) |
| F-3 | Functions `ratio`, `lag`, `coalesce`, `entry_mean`, `entry_median`, `srpe_load`, `fitness`, `fatigue`, `form`, `saved`; an optional window on every aggregate | **Accepted in part:** `ratio`, `lag` and `coalesce` are in the catalogue, and every reducer takes a window, `r(x, n)` or `r(x, days: n)`. **Rejected:** `entry_mean` and `entry_median` are the `entry` level of an aggregation pipeline; the other five name a domain and are template formulas (`PLAN.md` §4.5) |
| F-4 | Schedule version key `zone:` that pins slot clocks to a zone | **Rejected:** slot clocks follow the logical day's zone like every clock; a tracker's own zone is the reserved `day.zone` (`PLAN.md` §3.10) |
| F-5 | Goal keys `value_of: best \| latest \| trend` and `pace_window_days` | **Accepted in part:** `value_of` takes an expression, so best, latest and a trend are formulas. **Rejected:** `pace_window_days`; the 28-day pace window is an engine constant (`PLAN.md` §6.1) |
| F-6 | `value.substance` for a conversion that depends on what is measured | **Rejected:** it names a domain; a conversion between dimensions is unit data a template declares (`PLAN.md` §4.6) |
| F-7 | Streak defaults `grace_days: 1`, `freezes.max_banked: 2`, `unit` defaulting to the schedule's natural unit | **Accepted in part:** `unit` defaults to the schedule's natural unit. **Replaced:** `grace_days` defaults to 0, not 1 ([`defaults.md`](defaults.md)). **Rejected:** `freezes.max_banked` as a key; earned freezes come with the reserved `freezes.earned_by` (`PLAN.md` §3.10) |
| F-8 | A per-row factor key for a share of another measured value | **Rejected:** it names a domain; a template writes the factor as a field or a `define` (`PLAN.md` §4.5) |
| F-9 | `value.builtins.saved` and `value.builtins.supply` | **Rejected:** `value.builtins` is removed and never returns; both are template formulas (`PLAN.md` §3.4) |
| F-10 | Goal `baseline` keys `band: sd \| iqr` and `k` | **Rejected:** goal `baseline` is reserved (`PLAN.md` §3.10); its keys are settled when it is specified |

## The index

| # | Request | Verdict |
|---|---|---|
| I-1 | Each day roll-up keeps the day's `first` value and its count of pending entries | **Accepted,** whatever the index's storage: `first` rolls up as itself, and pending entries are drawn as ghost values ([`aggregation.md`](aggregation.md); `PLAN.md` §6.4) |
| I-2 | The roll-up builder calls the engine's `eligible`, `selectSources` and `split` before it writes a day roll-up | **Accepted:** the index and the engine share one definition of eligibility, source priority and splitting (`PLAN.md` §6.1) |
| I-3 | A generation counter per tracker, bumped when any of its rows change | **Accepted:** the input port carries it, and the engine's memo keys on it (`PLAN.md` §6.1) |
| I-4 | No rebuild when a settings change alters logical-day attribution | **Accepted:** an entry keeps the logical day of its heading, and each log file carries its own `tz` and `rollover`, so no settings change moves a past entry (`PLAN.md` §3.5, §6.2) |
| I-5 | Bucket states `open`, `uncertain`, `incomplete`, `notJudged`, `noTarget`, `beforeStart`; buckets carry `credit`, `expected` and coverage at two levels | **Accepted:** the states and members of `PLAN.md` §6.3 to §6.5 |
