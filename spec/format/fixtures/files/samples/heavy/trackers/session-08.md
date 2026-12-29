---
unicord: 1
type: tracker
id: "47b82f2e-f353-4642-b225-942a2eac3bd7"
name: session-08
title: Session 08
created: 2022-09-10
log_period: year
timing: session
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2022-09-10, period: week, field: dur, at_least: "3h"}]
---
A generated tracker of the heavy corpus.
