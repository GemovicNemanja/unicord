---
unicord: 1
type: tracker
id: "3b4bcf1c-7358-413a-98b4-76022b9ecf81"
name: activity
title: Active minutes
value: {kind: duration, label: Duration}
fields:
  activity: {kind: choice, options: [walk, brisk_walk, tennis, jog, run, cycling, swim, gardening, bands, weights, yoga], open: true}
  intensity: {kind: choice, options: [moderate, vigorous, none], default: moderate, label: Aerobic intensity}
  strength: {kind: check, default: false, label: Muscle-strengthening}
computed:
  equiv: {formula: "value * case(intensity, 'vigorous', 2, 'moderate', 1, 0)", display: {unit: min, format: decimal}, label: Moderate-equivalent minutes}
aggregate: {equiv: sum}
primary: equiv
week_start: mon
goals:
  aerobic: [{from: 2026-12-07, period: week, field: equiv, at_least: "150 min"}]
  strength-days: [{from: 2026-12-07, period: week, measure: days, where: "strength == true", at_least: 2}]
view: {chart: bars, period: week, tile: progress}
actions:
  - {id: walk-30, label: Walk 30m, value: "30m", fields: {activity: brisk_walk, intensity: moderate}}
---
