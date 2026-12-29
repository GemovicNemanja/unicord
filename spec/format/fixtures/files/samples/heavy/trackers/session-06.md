---
unicord: 1
type: tracker
id: "b6a24bcf-076e-4ea1-9aee-4ca321717c4f"
name: session-06
title: Session 06
created: 2022-06-28
log_period: year
timing: session
fields:
  mode: {kind: choice, options: [solo, pair, group, review]}
  parts_done: {kind: count}
aggregate: {dur: union_duration}
goals:
  weekly: [{from: 2022-06-28, period: week, field: dur, at_least: "3h"}]
---
A generated tracker of the heavy corpus.
