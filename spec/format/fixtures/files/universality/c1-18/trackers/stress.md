---
unicord: 1
type: tracker
id: "5f7b39f5-05a6-4a83-b5d6-e2426675b414"
name: stress
title: Daily stress
sensitivity: sensitive
value: {kind: scale, min: 0, max: 10, label: Stress}
fields:
  stressors: {kind: choice, multiple: true, options: [work, money, family, health], open: true}
polarity: limit
schedule: [{from: 2026-12-01, daily: true}]
metrics:
  week_avg: {level: day, formula: "mean(value, 7)", label: "7-day average"}
---
