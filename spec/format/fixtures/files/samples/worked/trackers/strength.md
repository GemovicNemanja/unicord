---
unicord: 1
type: tracker
id: "f19ee6e8-3a71-4633-b60e-b0f2acc0702b"
name: strength
title: Strength
created: 2026-10-05
template: training/strength@1
timing: session
fields:
  bodyweight: {kind: quantity, dimension: mass, unit: kg}
  srpe: {kind: scale, min: 1, max: 10, step: 0.5, label: Session RPE}
children:
  exercises:
    fields:
      ex: {kind: link, to: exercises, required: true}
      group: {kind: text, label: Superset}
    children:
      sets:
        fields:
          type: {kind: choice, options: [warmup, working, top, backoff, drop, failure, amrap], default: working}
          weight: {kind: quantity, dimension: mass, unit: kg, unit_keys: true}
          added: {kind: quantity, dimension: mass, unit: kg}
          assist: {kind: quantity, dimension: mass, unit: kg}
          reps: {kind: count, min: 0}
          rpe: {kind: scale, min: 6, max: 10, step: 0.5}
          rir: {kind: count, min: 0, max: 10}
          side: {kind: choice, options: [l, r]}
        computed:
          load: "case(parent.ex.load, 'bodyweight', entry.bw + coalesce(added, 0 kg), 'assisted', entry.bw - assist, weight)"
          e1rm: "if(reps <= 10, epley(load, reps + coalesce(rir, 10 - rpe, 0)), null)"
define:
  "epley(w, r)": "w * (1 + r / 30)"
computed:
  bw: "coalesce(bodyweight, asof(@weight, 7))"
  volume: "sum(exercises.sets[type != 'warmup' and reps >= 1], load * reps * if(parent.ex.per_hand and side == null, 2, 1))"
primary: volume
aggregate: {exercises.sets.e1rm: max}
records:
  - {of: exercises.sets.e1rm, best: max, group_by: exercises.ex}
  - {of: exercises.sets.load, best: max, group_by: exercises.ex, label: "{rm}RM", for_each: {rm: [1, 2, 3, 5, 8, 10], where: "reps >= rm"}}
goals:
  sessions: [{from: 2026-10-05, period: week, measure: entries, at_least: 3}]
  bench-100: [{from: 2026-10-05, period: lifetime, field: exercises.sets.e1rm, where: "exercises.ex == 'bench-press'", at_least: 100, by: 2027-06-30, start_value: 88}]
actions:
  - {id: start, label: Start session, start: true}
---
Every training session, with each exercise and its sets.
