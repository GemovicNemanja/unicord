---
unicord: 1
type: tracker
id: "7a7175cf-1ed8-401c-a40e-d7043f8b051a"
name: pomodoros
title: Pomodoros
created: 2026-12-01
template: habits/pomodoro@1
timing: session
fields:
  task: {kind: text}
  done: {kind: check, default: true}
  interruptions: {kind: count, default: 0}
goals:
  daily: [{from: 2026-12-01, period: day, measure: entries, where: "done", at_least: 8}]
actions:
  - {id: pomodoro, label: Start 25m, start: {max: "25m"}}
---
Focused blocks of 25 minutes.
