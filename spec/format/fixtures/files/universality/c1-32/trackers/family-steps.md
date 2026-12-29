---
unicord: 1
type: tracker
id: "70387d5b-d2d2-47c3-bb3c-99dd5bb8f44d"
name: family-steps
title: Family steps
value: {kind: count, min: 0, label: Steps}
fields:
  person: {kind: link, to: family, positional: true, required: true}
partition_by: person
week_start: mon
day: {rollover: "00:00"}
define:
  "rank_by(c, p, s)": "count(c[it.pts > p or (it.pts == p and it.steps > s)]) + 1"
  "day_end(d, off)": "datetime(add_days(d, 1), clock('00:00')) - off"
computed:
  points: {formula: "min(floor(value / 1000), 20)", aggregate: sum}
primary: points
metrics:
  pts: {formula: "sum(points)"}
  steps: {formula: "sum(value)"}
  rank: {formula: "rank_by(each(partitions), pts, steps)", rollup: none}
  lead_pts: {formula: "first(sort(each(partitions), by: [pts, steps], desc: true).pts)", rollup: none}
  lead_steps: {formula: "first(sort(each(partitions), by: [pts, steps], desc: true).steps)", rollup: none}
  to_lead: {formula: "if(rank == 1, 0, lead_pts - pts + if(steps > lead_steps, 0, 1))", rollup: none}
  final_through: {level: now, formula: "last(dates(add_days(today(), -2), add_days(today(), 1))[day_end(it, person.utc_offset) <= now()])", rollup: none}
view: {chart: bars, period: week}
---
