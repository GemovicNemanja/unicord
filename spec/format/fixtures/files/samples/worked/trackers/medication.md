---
unicord: 1
type: tracker
id: "0f7aa61a-64e3-49fc-9a5d-c66350487419"
name: medication
title: Medication
created: 2026-12-01
template: body/medication@1
sensitivity: sensitive
value: {kind: quantity, dimension: [mass, count], unit: mg, units_from: med}
fields:
  med: {kind: link, to: medications, positional: true, required: true}
  purpose: {kind: text}
partition_by: med
schedule:
  - {from: 2026-12-01, for: medicine-a, daily: true, at: ["07:00"], window_minutes: 60}
  - {from: 2026-12-01, for: vitamin-d, daily: true, at: ["07:00"], window_minutes: 60}
goals:
  under-max: [{from: 2026-12-01, period: day, for: medicine-b, at_most: "= med.max_daily"}]
  spacing: [{from: 2026-12-01, period: day, for: medicine-b, measure: min_gap, at_least: "4h"}]
actions:
  - {id: morning, label: Morning, entries: [{for: medicine-a, value: "50 ug"}, {for: vitamin-d, value: "1000 IU"}]}
reminders: {ignore_quiet_hours: true}
---
Every dose taken.
