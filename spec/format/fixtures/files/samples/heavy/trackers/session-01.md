---
unicord: 1
type: tracker
id: "9b0fa096-cbed-499c-909b-cff41406492f"
name: session-01
title: Session 01
created: 2021-12-25
log_period: year
timing: session
exclusive: desk
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2021-12-25, period: week, field: dur, at_least: "3h"}]
actions:
  - {id: start, label: Start, start: {switch: true}}
---
A generated tracker of the heavy corpus.
