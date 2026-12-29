---
unicord: 1
type: tracker
id: "e394f8e1-5c37-4796-8de3-7213ee70c3f3"
name: session-02
title: Session 02
created: 2022-01-31
log_period: year
timing: session
exclusive: desk
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2022-01-31, period: week, field: dur, at_least: "3h"}]
actions:
  - {id: start, label: Start, start: {switch: true}}
---
A generated tracker of the heavy corpus.
