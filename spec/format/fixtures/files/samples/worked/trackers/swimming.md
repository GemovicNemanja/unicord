---
unicord: 1
type: tracker
id: "30c2067e-ed7e-4dad-9953-c5aeef4ab23e"
name: swimming
title: Swimming
created: 2026-12-01
template: training/swimming@1
timing: session
fields:
  pool: {kind: quantity, dimension: length, unit: m, default: 25}
children:
  sets:
    fields:
      lengths: {kind: count, min: 1, required: true}
      stroke: {kind: choice, options: [free, back, breast, fly, im, kick, pull], default: free}
      dur: {kind: duration}
      rest: {kind: duration}
    computed:
      dist: "lengths * entry.pool"
      pace: {formula: "dur / dist", display: {per: "100 m", format: "m:ss"}}
computed:
  dist: "sum(sets.dist)"
primary: dist
view: {display_unit: m}
---
Every swim, one row per set.
