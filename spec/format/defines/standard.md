---
unicord: 1
type: registry
name: standard
version: 1
define:
  "day_of_month(d)": "days_between(date_of(year(d), month(d), 1), d) + 1"
  "weekday_name(d)": "case(weekday(d), 1, 'mon', 2, 'tue', 3, 'wed', 4, 'thu', 5, 'fri', 6, 'sat', 'sun')"
  "is_weekend(d)": "weekday(d) >= 6"
  "start_of_week(d, ws)": "add_days(d, -mod(weekday(d) - ws, 7))"
  "start_of_month(d)": "date_of(year(d), month(d), 1)"
  "end_of_month(d)": "date_of(year(d), month(d), 31)"
  "start_of_year(d)": "date_of(year(d), 1, 1)"
  "end_of_year(d)": "date_of(year(d), 12, 31)"
  "month_index(d)": "year(d) * 12 + month(d) - 1"
  "months_between(a, b)": "month_index(b) - month_index(a) - if(day_of_month(b) < day_of_month(a) and b != end_of_month(b), 1, 0)"
  "years_between(a, b)": "floor(months_between(a, b) / 12)"
  "iso_year(d)": "year(add_days(d, 4 - weekday(d)))"
  "iso_week(d)": "floor((day_of_year(add_days(d, 4 - weekday(d))) - 1) / 7) + 1"
  "minutes_of_day(t)": "hour(t) * 60 + minute(t)"
  "overlap_days(a1, b1, a2, b2)": "max(0, days_between(max(a1, a2), min(b1, b2)) + 1)"
  "is_workday(d, off)": "weekday(d) <= 5 and not (d in off)"
  "workdays_between(a, b, off)": "count(dates(a, b)[is_workday(it, off)])"
  "weekday_on_or_after(d, wd)": "add_days(d, mod(wd - weekday(d), 7))"
  "weekday_on_or_before(d, wd)": "add_days(d, -mod(weekday(d) - wd, 7))"
  "nth_weekday_any(y, m, wd, n)": "if(n > 0, add_days(weekday_on_or_after(date_of(y, m, 1), wd), 7 * (n - 1)), add_days(weekday_on_or_before(date_of(y, m, 31), wd), 7 * (n + 1)))"
  "nth_weekday(y, m, wd, n)": "if(month(nth_weekday_any(y, m, wd, n)) == month(date_of(y, m, 1)), nth_weekday_any(y, m, wd, n), null)"
  "is_nth_weekday(d, wd, n)": "d == nth_weekday(year(d), month(d), wd, n)"
  "is_last_workday(d, off)": "d == last(dates(start_of_month(d), end_of_month(d))[is_workday(it, off)])"
  "is_every_weeks(d, anchor, n)": "d >= anchor and mod(days_between(anchor, d), 7 * n) == 0"
  "is_every_months(d, anchor, n)": "d >= anchor and mod(month_index(d) - month_index(anchor), n) == 0 and d == date_of(year(d), month(d), day_of_month(anchor))"
  "is_yearly(d, m, day)": "d == date_of(year(d), m, day)"
  "next_workday(d, off)": "next_date(d, is_workday(it, off), max: 31)"
  "add_workdays(d, n, off)": "next_date(add_days(d, 1), is_workday(it, off) and workdays_between(add_days(d, 1), it, off) == n, max: 366)"
  "lowest(c, k)": "slice(sort(c), 1, k)"
  "highest(c, k)": "slice(sort(c, desc: true), 1, k)"
  "nth_smallest(c, k)": "first(slice(sort(c), k, k))"
  "nth_largest(c, k)": "first(slice(sort(c, desc: true), k, k))"
  "sum_lowest(c, k)": "sum(lowest(c, k))"
  "mean_lowest(c, k)": "mean(lowest(c, k))"
  "sum_highest(c, k)": "sum(highest(c, k))"
  "mean_highest(c, k)": "mean(highest(c, k))"
  "trimmed_mean(c, lo, hi)": "mean(slice(sort(c), lo + 1, -(hi + 1)))"
  "rank_asc(c, v)": "count(c[it < v]) + 1"
  "rank_desc(c, v)": "count(c[it > v]) + 1"
  "argmax(m)": "first(sort(keys(m), by: pick(m, it), desc: true))"
  "argmin(m)": "first(sort(keys(m), by: pick(m, it)))"
  "unseen(all, seen)": "all[not (it in seen)]"
  "pct(part, whole)": "if(whole > 0, part / whole, null)"
  "tan(a)": "sin(a) / cos(a)"
  "asin(x)": "atan2(x, sqrt(1 - x ^ 2))"
  "acos(x)": "atan2(sqrt(1 - x ^ 2), x)"
  "pi()": "number(atan2(0, -1), 'rad')"
  "hav(a)": "sin(a / 2) ^ 2"
  "distance(a, b)": "2 * 6371.0088 km * number(asin(sqrt(hav((b.lat - a.lat) * 1 deg) + cos(a.lat * 1 deg) * cos(b.lat * 1 deg) * hav((b.lon - a.lon) * 1 deg))), 'rad')"
---
The standard define pack: generic defines every file may call, in scope after the file's own and `registry.md`'s ([expressions.md](../expressions.md#defines)).

- Every name and body is about numbers, dates, collections, maps or `geo` values, and every line of this file passes the domain-word test. Calendar, sport, religious, medical and financial rules are defines in templates.
- Each body calls only functions of [functions.json](../functions.json) and the defines above it, and fits `formula_nodes`. Every body has cases in `spec/engine`'s `fixtures/defines.json`. A released body never changes: a correction ships under a new name, and the old one reports `define_deprecated` naming it. New defines may come in any release.
- Nothing here reads a setting or a tracker key; the week start, the days off and the anchor are parameters.
- `d`, `a` and `b` are dates, `t` a time or instant, `wd` and `ws` ISO weekday numbers (Monday 1), `m` a month 1 to 12, `y` a year, `n` a count (in `nth_weekday`, 1 to 5 from the start of the month or -1 and -2 from its end), `off` a collection of days off, `c` a collection of comparable values, `k` a 1-based position or count, `anchor` the first date of a cycle, and `a` and `b` in `distance` `geo` values. `workdays_between`, `overlap_days` and `months_between` count both ends; `distance` is the great circle on the mean radius.
