---
unicord: 1
type: tracker
id: "b192f2a8-fb46-4100-9256-528d6e7092ad"
name: gym
title: Gym
created: 2026-11-30
timing: session
value: {kind: choice, options: [push, pull, legs], label: Split}
partition_by: value
plan: true
children:
  exercises:
    fields:
      ex: {kind: link, to: exercises, required: true}
    computed:
      ex_vol: {formula: "sum(sets.vol)", unit: kg}
      last_vol: {formula: "sum(same_ex(last_with(each(entries), ex, entry.when).exercises, ex).sets.vol)", unit: kg}
      vs_last: {formula: "ex_vol / last_vol - 1", unit: "%", label: vs last time}
      last_time: {formula: "sets_text(same_ex(last_with(each(entries), ex, entry.when).exercises, ex).sets[type == 'working'])", label: Last time}
    children:
      sets:
        fields:
          type: {kind: choice, options: [warmup, working], default: working}
          weight: {kind: quantity, dimension: mass, unit: kg, unit_keys: true}
          reps: {kind: count, min: 0}
          rpe: {kind: scale, min: 6, max: 10, step: 0.5}
          note: {kind: text}
        computed:
          vol: {formula: "if(type == 'working', weight * reps * if(parent.ex.per_hand, 2, 1), null)", unit: kg}
          e1rm: {formula: "if(type == 'working', epley(weight, reps), null)", unit: kg}
          hard: "type == 'working' and coalesce(rpe, 7) >= 7"
define:
  "epley(w, r)": "w * (1 + r / 30)"
  "last_with(es, e, t)": "last(es[it.when < t and e in it.exercises.ex])"
  "same_ex(rows, e)": "rows[it.ex == e]"
  "sets_text(sets)": "scan(sets, '', format('{0}{1} × {2}  ', acc, x.weight, x.reps))"
computed:
  volume: {formula: "sum(exercises.sets.vol)", unit: kg}
  vs_last: {formula: "volume / prev(volume) - 1", unit: "%", label: Volume vs last same split}
  hard_sets: "count(exercises.sets[hard])"
primary: volume
aggregate: {exercises.sets.e1rm: max, exercises.sets.vol: sum}
records:
  - {of: exercises.sets.e1rm, best: max, group_by: exercises.ex, label: e1RM}
actions:
  - {id: start, label: Start session, start: true}
---
