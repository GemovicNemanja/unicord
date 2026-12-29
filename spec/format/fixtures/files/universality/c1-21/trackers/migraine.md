---
unicord: 1
type: tracker
id: "74f2536b-61e2-4560-bb9f-0244fea833ca"
name: migraine
title: Headache diary
sensitivity: sensitive
timing: session
day: {rollover: "00:00", attribute_to: split}
fields:
  severity: {kind: scale, min: 0, max: 3, labels: [none, mild, moderate, severe], required: true}
  type: {kind: choice, options: [migraine, tension, other], default: migraine}
  aura: {kind: check, default: false}
  symptoms: {kind: choice, multiple: true, options: [nausea, light_sensitivity, sound_sensitivity], open: true}
  triggers: {kind: choice, multiple: true, options: [sleep, stress, alcohol, skipped_meal, weather, screens], open: true}
  relief_2h: {kind: check, label: Pain-free or relief at 2 h}
computed:
  on_period: "coalesce(index(asof(@cycle.flow, 0)), -1) >= 1"
metrics:
  response: {formula: "share(relief_2h)", unit: "%"}
---
