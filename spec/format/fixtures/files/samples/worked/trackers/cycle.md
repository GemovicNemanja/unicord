---
unicord: 1
type: tracker
id: "715ab410-53c8-4bd8-8939-3f205f0dbd2f"
name: cycle
title: Cycle
created: 2026-12-01
template: body/cycle@1
sensitivity: sensitive
fields:
  start: {kind: check, default: false, label: First day}
  flow: {kind: scale, min: 0, max: 4, labels: [none, spotting, light, medium, heavy]}
  symptoms: {kind: choice, multiple: true, options: [cramps, headache, bloating, tender, low_mood], open: true}
cardinality: {max: 1, per: day}
metrics:
  cycle_day: {level: day, formula: "days_since(start) + 1"}
  cycle_length: "time_between(start, 6)"
---
One line a day while it matters.
