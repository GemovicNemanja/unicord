# Time and periods

What the engine counts as a day, which day is today, which instant a clock under a heading names, and how days group into periods, buckets and rolling windows. Every case is in `fixtures/time.json`, whose cases are time cases (below).

## Days, instants and zones

- **A date** is a day of the proleptic Gregorian calendar, which the engine counts as days since 1970-01-01. **An instant** is milliseconds since 1970-01-01T00:00Z. A zone is an IANA name, always passed in; the engine never reads the device's zone.
- **Offset changes.** Where a zone's offset changes, a date and a time of day name no instant, inside a gap when clocks go forward, or two, inside an overlap when they go back.

## The logical day

- **Its zone and rollover.** A day held by a log is cut by the `tz` and `rollover` that log carries. A day with no log yet is cut by what a write at that moment would copy into a new log: the zone the setting `time.logical_day_zone` names, and the tracker's `day.rollover`, else the setting `time.day_starts_at`. Case: `rollover-precedence`.
- **Its window** runs from the day at the rollover to the next day at the rollover. A rollover inside a gap starts the day at the first instant after the gap, and one inside an overlap at the earlier instant. A day therefore lasts 23, 24 or 25 hours, or half an hour less or more in a zone that shifts by 30 minutes. Cases: `day-across-a-one-hour-shift`, `day-across-a-half-hour-shift`, `rollover-inside-a-gap`, `rollover-inside-an-overlap`.
- **The day of an instant** is the day whose window holds it. Case: `day-of-an-instant`.
- **Today** is the day of the clock's instant. With `time.logical_day_zone: where_you_are` it is read in the device's zone; with `home_zone`, in the zone of the tracker's log, or the device's when the tracker has none. Trackers with different rollovers can be on different days. A day lived across zones is not measured again: a day is the entries filed under its heading, and no zone history is kept. Case: `today-follows-the-zone-you-are-in`.

## Clocks under a heading

A clock written under day D's heading falls on D when it is not earlier than the rollover, else on the day after, and names that date and time of day in its own offset when it carries one, else in the log's zone. Inside a gap it names no instant, and the first instant after the gap is the one a fix would move it to; inside an overlap it names the earlier instant. How a line reports either is the log contract's. A clock without an offset names an instant inside D's window. A clock with an offset names its own instant, which may fall outside that window, as `clock-under-a-heading`'s `travel-offset` does; its entry still counts toward D, the day of its heading. Cases: `clock-under-a-heading`, `clock-across-an-offset-change`.

## Periods

The periods are `day`, `week`, `month`, `quarter`, `year` and `lifetime`.

- **A week** starts on the week start: the `week_start` of the goal or panel, else of the tracker, else the setting `time.week_starts_on`. Case: `weeks-follow-the-week-start`.
- **A year** starts on `year_start`, 1 January when none is written. A year start whose month lacks the day, such as `02-29` in a common year or `04-31`, falls on the month's last day. **A quarter** is three months counted from the year start, each starting on the year start's day of the month, clamped the same way. **A month** is a calendar month whatever the year start. Case: `years-and-quarters-follow-the-year-start`.
- **The lifetime** has no calendar span: its one bucket runs from its origin to the last day asked for.
- Changing the week start or the year start groups the same days again: a bucket is a view of the calendar, not data.

## Buckets

- **Which buckets.** Asked for a period over a range of dates, the engine gives every bucket of that period that holds a day of the range, in time order, each whole: a bucket keeps its own start and end where the range cuts it. The lifetime gives one bucket, from the origin to the range's last day, and none when the origin is after the range. Cases: `weeks-follow-the-week-start`, `lifetime-bucket`.
- **State.** A bucket is `closed` when it ends before today, `open` when it holds today and `future` when it starts after today. Its elapsed end is the earlier of its end and today; a future bucket has none.
- **Days counted.** A bucket's denominator counts its days from the later of its start and the origin to its elapsed end. The origin is the first day of what the bucket measures, a tracker's `created` day, so a tracker created on a Thursday has data for 3 of 3 days on Saturday, not of 7. Today counts only once it has data, so a morning with nothing logged never lowers a mean. Case: `bucket-states-and-days`.
- **The first partial period.** The bucket that holds a goal's first `from` is its first partial period when `from` falls after the bucket's first day; how a goal judges it is [`defaults.md`](defaults.md)'s. Case: `first-partial-period`.

## Rolling windows

`last_7_days`, `last_30_days` and `rolling_days: N` are the last 7, 30 or N days, today included: one open bucket that ends today. Its days are counted like any bucket's. Case: `rolling-windows`.

## Time cases

A time case asks one question of the rules above in a calendar context. Its shape is [`time-case.schema.json`](time-case.schema.json); it follows Keel's fixture-manifest convention, and compares as an engine case does ([`fixtures.md`](fixtures.md), Comparing): only what is named, dates as written, and `{"datetime": …}` as instants.

- **The context** is `input`'s `json` value. `clock` is the injected clock, as in an engine case. `settings` holds `time.*` keys; every other key has its catalogue default. `tracker` holds the tracker keys time reads, as its frontmatter writes them, and its `created` day, the origin of its buckets; without `created`, the origin is the first day of the range. `log` holds the `tz` and `rollover` of the log that holds the days asked about; without it, no log holds them.
- **Today** in every query is the tracker's today in that context.

| Call | Further members | What the case expects |
|---|---|---|
| `today` | | `date` |
| `day` | `at`, an instant | `date`, the logical day holding it |
| `window` | `date` | `start` and `end`, instants; `hours`, its length |
| `clock` | `date`, the heading; `clock`, `HH:MM` or `HH:MM:SS` with an optional offset | `resolution` (`exact`, `ambiguous` or `nonexistent`) and `instant`: the instant named, the earlier when ambiguous, the first after the gap when nonexistent |
| `buckets` | `period` with `range`, or `rolling_days`; `from`, a goal's first `from`; `today_has_data`, default false | `buckets`, each with `start`, `end`, `state`, `elapsed_end`, `days` (the days counted) and, given `from`, `first_partial` |

A variant has a `name`, an `expected`, and any of `clock`, `settings`, `tracker`, `log` and `query`. `settings` replaces the case's keys one by one; the others replace the case's member, and `null` removes `tracker` or `log`.
