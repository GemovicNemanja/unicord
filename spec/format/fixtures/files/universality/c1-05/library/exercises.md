---
unicord: 1
type: collection
id: "7d16d5f1-5e03-4e2e-a0fa-c244f88ab1c1"
name: exercises
option_sets:
  muscles: [chest, front_delts, side_delts, rear_delts, triceps, biceps, lats, upper_back, quads, hamstrings, glutes, calves, core]
fields:
  equipment: {kind: choice, options: [barbell, dumbbell, machine, cable, bodyweight], open: true}
  per_hand: {kind: check, default: false, label: Weight entered per hand}
  muscles: {kind: map, keys: $muscles, value: {kind: scale, min: 0, max: 1, step: 0.5}}
---
