---
unicord: 1
type: tracker
id: "0a99b6a2-121f-4fe4-93cd-7e5059d6b21e"
name: session-04
title: Session 04
created: 2022-04-15
log_period: year
timing: session
exclusive: desk
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2022-04-15, period: week, field: dur, at_least: "3h"}]
actions:
  - {id: start, label: Start, start: {switch: true}}
---
A generated tracker of the heavy corpus.
