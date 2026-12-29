---
unicord: 1
type: tracker
id: "708ee581-1e7b-47b7-b667-118d25a330b9"
name: water
title: Water
created: 2026-12-14
template: habits/water@1
value: {kind: quantity, dimension: volume, unit: mL, presets: ["250 mL", "500 mL"]}
goals:
  daily: [{from: 2026-12-14, period: day, at_least: 2000}]
streak: {enabled: true, threshold: "goal:daily", never_miss_twice: true}
view: {chart: bars, period: week, tile: progress, display_unit: L}
---
Counts: water, tea, sparkling water. Does not count: coffee, juice.
