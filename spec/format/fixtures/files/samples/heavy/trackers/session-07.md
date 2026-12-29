---
unicord: 1
type: tracker
id: "c734dc3f-e6da-4b1e-b760-c05f97075dce"
name: session-07
title: Session 07
created: 2022-08-04
log_period: year
timing: session
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2022-08-04, period: week, field: dur, at_least: "3h"}]
---
A generated tracker of the heavy corpus.
