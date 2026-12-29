---
unicord: 1
type: tracker
id: "45d4e071-6d8c-4415-a11f-d9a4e3d564a2"
name: session-03
title: Session 03
created: 2022-03-09
log_period: year
timing: session
exclusive: desk
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2022-03-09, period: week, field: dur, at_least: "3h"}]
actions:
  - {id: start, label: Start, start: {switch: true}}
---
A generated tracker of the heavy corpus.
