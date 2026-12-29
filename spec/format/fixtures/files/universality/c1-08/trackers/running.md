---
unicord: 1
type: tracker
id: "b1bc8000-a2a8-44ec-9840-ad20c0cf9d7e"
name: running
title: Running
created: 2026-11-02
timing: session
week_start: mon
value: {kind: choice, options: [easy, tempo, long, race], label: Type}
fields:
  dist: {kind: quantity, dimension: length, unit: km, required: true}
  moving: {kind: duration, required: true, label: Moving time}
  avg_hr: {kind: quantity, unit: bpm}
  shoe: {kind: link, to: gear, positional: true}
children:
  splits:
    fields:
      dist: {kind: quantity, dimension: length, unit: km, unit_keys: true}
      dur: {kind: duration, required: true}
      hr: {kind: quantity, unit: bpm}
    computed:
      pace: {formula: "dur / dist", display: {unit: "min/km", format: "m:ss"}}
partition_by: shoe
define:
  "win_dur(c, i, k)": "sum(slice(c, i - k + 1, i).dur)"
  "win_dist(c, i, k)": "sum(slice(c, i - k + 1, i).dist)"
  "best_window(c, k)": "scan(c, null, if(position() >= k and win_dist(c, position(), k) >= k * 1 km, min(coalesce(acc, win_dur(c, position(), k)), win_dur(c, position(), k)), acc))"
computed:
  pace: {formula: "moving / dist", display: {unit: "min/km", format: "m:ss"}}
  best_5k: {formula: "best_window(splits, 5)", display: {format: "m:ss"}}
  best_10k: {formula: "best_window(splits, 10)", display: {format: "h:mm:ss"}}
primary: dist
aggregate: {dist: sum, moving: sum}
metrics:
  last_week: {formula: "lag(dist, 7)", unit: km}
  limit: {formula: "1.1 * last_week", unit: km, precision: 1}
  jump: {formula: "dist / last_week - 1", unit: "%", precision: 1}
  week_km: {level: now, period: week, formula: "sum(dist)", unit: km}
  last_week_km: {level: now, formula: "sum(each(entries)[between(it.date, add_days(start_of_week(today(), 1), -7), add_days(start_of_week(today(), 1), -1))].dist)", unit: km}
  shoe_km: {level: now, formula: "shoe.start_km + sum(dist)", unit: km, rollup: none}
goals:
  ramp: [{from: 2026-11-02, period: week, field: dist, at_most: "= 1.1 * lag(dist, 7)", scope: pooled}]
  warn: [{from: 2026-03-01, period: lifetime, field: dist, at_most: "= shoe.warn_at - shoe.start_km"}]
  retire: [{from: 2026-03-01, period: lifetime, field: dist, at_most: "= shoe.retire_at - shoe.start_km"}]
records:
  - {of: moving, best: min, level: entry, label: "Best {size} km run", for_each: {size: [5, 10], where: "dist >= size * 1 km and dist <= size * 1.02 km"}}
  - {of: dist, best: max, level: entry}
  - {of: best_5k, best: min, level: entry, label: Best 5 km inside a run}
  - {of: best_10k, best: min, level: entry, label: Best 10 km inside a run}
rules:
  - {id: ramp, per: all, when: "week_km > 1.1 * last_week_km", then: notify, say: "{week_km} this week, over {1.1 * last_week_km}"}
  - {id: shoe-warn, when: "shoe_km >= shoe.warn_at", then: notify, say: "{shoe.title} at {shoe_km}, past {shoe.warn_at}"}
  - {id: shoe-retire, when: "shoe_km >= shoe.retire_at", then: notify, say: "{shoe.title} at {shoe_km}: time to replace them"}
---
