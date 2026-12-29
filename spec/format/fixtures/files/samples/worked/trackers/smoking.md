---
unicord: 1
type: tracker
id: "067ea999-9201-4b69-9c0f-b298eeca3ab4"
name: smoking
title: Smoking
created: 2026-11-01
template: habits/quit-or-cut-down@1
units: {cig: {dimension: count, label: cigarette}}
value: {kind: count, unit: cig}
fields:
  trigger: {kind: choice, options: [coffee, stress, social, after_meal, boredom], open: true}
polarity: limit
day: {empty: zero}
goals:
  smoke-free: [{from: 2026-11-01, period: day, at_most: 0}]
streak: {enabled: true, threshold: "goal:smoke-free"}
metrics:
  saved: "(15 cig * days_between(date('2026-11-01'), today()) - sum_since(value, date('2026-11-01'))) * 0.40 EUR/cig"
actions:
  - {id: plus-one, label: "+1", value: 1}
---
Every cigarette. A day without a line is a clean day.
