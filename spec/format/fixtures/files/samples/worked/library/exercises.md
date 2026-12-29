---
unicord: 1
type: collection
id: "efea430d-a2f7-47ff-94da-2c60bf5a846a"
name: exercises
title: Exercises
template: training/exercises@1
item_title: Exercise
option_sets:
  muscles: [chest, front_delts, side_delts, rear_delts, triceps, biceps, lats, upper_back, quads, hamstrings, glutes, calves, core]
fields:
  equipment: {kind: choice, options: [barbell, dumbbell, kettlebell, machine, cable, bodyweight, band], open: true}
  load: {kind: choice, options: [external, bodyweight, assisted], default: external}
  per_hand: {kind: check, default: false}
  muscles: {kind: map, keys: $muscles, value: {kind: scale, min: 0, max: 1, step: 0.5}}
---
Exercises the strength tracker links.
