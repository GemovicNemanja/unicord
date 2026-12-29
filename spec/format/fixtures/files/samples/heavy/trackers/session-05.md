---
unicord: 1
type: tracker
id: "bf269acd-5bea-4eff-bb7d-3314a4ac2064"
name: session-05
title: Session 05
created: 2022-05-22
log_period: year
timing: session
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2022-05-22, period: week, field: dur, at_least: "3h"}]
---
A generated tracker of the heavy corpus.
