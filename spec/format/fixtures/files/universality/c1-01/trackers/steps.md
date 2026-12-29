---
unicord: 1
type: tracker
id: "1533d6ce-f317-451a-9c41-5ae11056d27e"
name: steps
title: Steps
icon: target
created: 2026-11-25
value: {kind: count, min: 0, label: Steps}
fields:
  source: {kind: choice, options: [phone, watch], required: true}
aggregate:
  value: {day: max, period: sum}
define:
  "step_goal(d)": "if(weekday(d) >= 6, 8000, 10000)"
metrics:
  met: {level: day, formula: "if(value >= step_goal(bucket_start()), 1, 0)"}
  met_days: "sum(met)"
  daily_avg: {formula: "round(value / 7, 0)", label: Daily average}
primary: value
week_start: mon
goals:
  daily: [{from: 2026-11-25, period: day, at_least: "= step_goal(bucket_start())"}]
streak: {enabled: true, threshold: "goal:daily", freezes: {count: 1, per: week}}
view: {chart: bars, period: week, tile: progress}
widget_controls: none
---
Steps per day from the phone and the watch; the day counts the higher of the two.
