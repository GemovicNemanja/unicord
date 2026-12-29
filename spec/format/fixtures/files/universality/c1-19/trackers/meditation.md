---
unicord: 1
type: tracker
id: "12f40355-1bd2-4877-a0ea-1f45107fe5e9"
name: meditation
title: Meditation
value: {kind: duration, presets: ["10m", "20m"], label: Minutes}
fields:
  type: {kind: choice, options: [guided, unguided, breathwork]}
  app: {kind: text}
day: {rollover: "00:00"}
define:
  "met(v)": "coalesce(v, 0 min) >= 10 min"
schedule: [{from: 2026-01-01, daily: true}]
goals:
  daily: [{from: 2026-01-01, period: day, at_least: "10m"}]
streak: {enabled: true, threshold: "= met(value)"}
metrics:
  run: {level: day, formula: "scan(value, 0, if(met(x), acc + 1, 0))", label: Days in a row}
rules:
  - {id: milestone, "on": day, for_each: {k: [50, 100]}, when: "run >= k", then: notify, say: "{k} days in a row of 10 minutes or more"}
view: {chart: heatmap, period: year, tile: progress}
actions:
  - {id: ten, label: "10 min", value: "10m", fields: {type: unguided}}
  - {id: twenty-guided, label: "20 min guided", value: "20m", fields: {type: guided}}
---
