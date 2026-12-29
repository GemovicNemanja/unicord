---
unicord: 1
type: tracker
id: "684328d9-22d6-4740-9e24-5bdc2f3cf11a"
name: sleep
title: Sleep
created: 2026-12-01
template: body/sleep@1
timing: session
sensitivity: sensitive
day: {attribute_to: end}
value: {kind: duration, label: Asleep}
fields:
  quality: {kind: scale, min: 1, max: 5}
  wakeups: {kind: count}
children:
  stages:
    fields:
      stage: {kind: choice, options: [awake, light, deep, rem], required: true}
      span: {kind: range, of: {kind: time}, required: true}
computed:
  deep: "sum(stages[stage == 'deep'].span.dur)"
  rem: "sum(stages[stage == 'rem'].span.dur)"
  efficiency: {formula: "value / entry.dur", unit: "%"}
sources: ["import:health-export", menu]
---
Each night, from going to bed to getting up.
