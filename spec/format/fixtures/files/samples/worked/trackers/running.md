---
unicord: 1
type: tracker
id: "015b38ad-c718-44f8-aaaf-4f6e3f27a952"
name: running
title: Running
created: 2026-12-01
template: training/running@1
timing: session
fields:
  dist: {kind: quantity, dimension: length, unit: km, required: true}
  avg_hr: {kind: quantity, unit: bpm}
  rpe: {kind: scale, min: 1, max: 10}
  shoe: {kind: link, to: gear}
children:
  splits:
    fields:
      dist: {kind: quantity, dimension: length, unit: km, unit_keys: true}
      dur: {kind: duration, required: true}
      hr: {kind: quantity, unit: bpm}
    computed:
      pace: {formula: "dur / dist", display: {unit: min/km, format: "m:ss"}}
computed:
  pace: {formula: "entry.dur / dist", display: {unit: min/km, format: "m:ss"}}
  load: "coalesce(rpe, 5) * number(entry.dur, 'min')"
metrics:
  fitness: {level: day, formula: "ema(load, tau: 42, fill: 'zero')"}
  fatigue: {level: day, formula: "ema(load, tau: 7, fill: 'zero')"}
  form: {level: day, formula: "lag(fitness, 1) - lag(fatigue, 1)"}
aggregate: {dist: sum, splits.hr: {entry: weighted_mean, weight: dur}}
primary: dist
records:
  - {of: pace, best: min, level: entry, where: "dist >= 5 km", label: Fastest 5 km and more}
  - {of: dist, best: max, level: entry}
---
Every run, with splits when the watch gives them.
