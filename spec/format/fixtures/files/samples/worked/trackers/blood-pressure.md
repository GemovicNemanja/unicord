---
unicord: 1
type: tracker
id: "08d9213b-81da-400e-b163-e6b2592fdf40"
name: blood-pressure
title: Blood pressure
created: 2026-12-01
template: body/blood-pressure@1
fields:
  sys: {kind: quantity, unit: mmHg, min: 60, max: 260, required: true}
  dia: {kind: quantity, unit: mmHg, min: 30, max: 160, required: true}
  pulse: {kind: quantity, unit: bpm}
  arm: {kind: choice, options: [left, right]}
  posture: {kind: choice, options: [seated, standing, lying], default: seated}
primary: sys
aggregate: {sys: mean, dia: mean, pulse: mean}
cardinality: {max: 4, per: day}
goals:
  weekly: [{from: 2026-12-01, period: week, field: sys, at_most: 130}]
---
Readings at rest, two at a time.
