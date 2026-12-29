---
unicord: 1
type: tracker
id: "ed4da437-d49f-4713-8688-2cc3f651a8e9"
name: night
title: Night
created: 2022-08-25
timing: session
sensitivity: sensitive
day: {attribute_to: end}
value: {kind: duration, label: Asleep}
fields:
  quality: {kind: scale, min: 1, max: 5}
children:
  phases:
    fields:
      phase: {kind: choice, options: [low, mid, high], required: true}
      span: {kind: range, of: {kind: time}, required: true}
computed:
  high: "sum(phases[phase == 'high'].span.dur)"
  efficiency: {formula: "value / entry.dur", unit: "%"}
sources: ["import:export", menu]
---
Each night, filed under the day it ends.
