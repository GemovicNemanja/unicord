---
unicord: 1
type: tracker
id: "4e47d217-bb15-4617-882a-aa55c658832f"
name: hiit
title: Home HIIT
created: 2026-11-30
timing: session
week_start: mon
fields:
  plan: {kind: link, to: routines, positional: true, default: living-room-hiit}
  stop_reason: {kind: text}
  effort: {kind: scale, min: 1, max: 10}
children:
  rounds:
    max_rows: 10
    fields:
      jump_squats: {kind: count, min: 0}
      push_ups: {kind: count, min: 0}
      mountain_climbers: {kind: count, min: 0}
      burpees: {kind: count, min: 0}
      plank: {kind: check, label: Plank held}
    computed:
      round_no: "position()"
define:
  "planned_sessions()": "4"
computed:
  rounds_done: "count(rounds)"
  complete: "rounds_done >= plan.rounds"
  work_time: {formula: "rounds_done * plan.move_count * plan.work", display: {format: "m:ss"}}
  burpees: "sum(rounds.burpees)"
  burpee_change: {formula: "if(complete, burpees / prev(burpees, complete) - 1, null)", unit: "%"}
  planned_rounds: "plan.rounds"
metrics:
  round_completion: {formula: "sum(rounds_done) / (planned_sessions() * last(planned_rounds))", unit: "%", label: Rounds of planned}
primary: work_time
schedule: [{from: 2026-12-07, count: 4, per: week}]
goals:
  sessions: [{from: 2026-11-30, period: week, measure: entries, at_least: "= planned_sessions()"}]
actions:
  - {id: start, label: Start HIIT, start: {max: "25m"}}
---
