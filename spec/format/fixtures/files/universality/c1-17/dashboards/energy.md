---
unicord: 1
type: dashboard
id: "21296936-4a61-49bb-b1ea-c151cf9ce204"
name: energy
title: Energy
panels:
  - {label: Slots this week, tracker: energy, field: value, group_by: slot, stat: count, chart: table, period: week}
  - {label: Completeness Mon-Wed, tracker: energy, field: completeness, chart: number, period: {from: 2026-12-07, to: 2026-12-09}}
  - {label: Energy by slot, tracker: energy, field: value, group_by: slot, stat: mean, chart: bars, period: month}
  - {label: Afternoon dip, tracker: energy, field: dip, stat: mean, chart: number, period: week}
  - {label: Morning, tracker: energy, field: morning_ok, chart: strip, period: week}
  - {label: Afternoon, tracker: energy, field: afternoon_ok, chart: strip, period: week}
  - {label: Evening, tracker: energy, field: evening_ok, chart: strip, period: week}
  - {label: Slots per day, chart: table, tracker: energy, source: days, period: week, columns: [{id: m, expr: "morning_ok", label: Morning}, {id: a, expr: "afternoon_ok", label: Afternoon}, {id: e, expr: "evening_ok", label: Evening}]}
---
