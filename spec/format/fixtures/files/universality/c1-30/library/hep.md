---
unicord: 1
type: collection
id: "61df5caf-780a-4c6e-b37f-fd277f4d544a"
name: hep
item_title: Exercise
fields:
  group: {kind: choice, options: [stretch, strengthen], required: true}
  days: {kind: choice, multiple: true, options: [mon, tue, wed, thu, fri, sat, sun]}
  sets: {kind: count, min: 1, required: true}
  reps: {kind: count, min: 1}
  hold: {kind: duration}
  per_side: {kind: check, default: false}
  side: {kind: choice, options: [left, right]}
  step: {kind: duration, label: Progression step}
  band: {kind: check, default: false}
---
