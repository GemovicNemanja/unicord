---
unicord: 1
type: tracker
id: "8c076054-cc32-4362-93ee-19ef3c99e1f4"
name: symptoms
title: Symptoms
created: 2026-12-01
template: body/symptoms@1
sensitivity: sensitive
value: {kind: tags}
entry_tags:
  groups: {symptom: [headache, migraine, nausea, bloating, fatigue, rash, brain_fog]}
  intensity: {min: 1, max: 3}
  open: true
fields:
  suspects: {kind: list, of: {kind: link, to: [foods, entry]}}
---
Symptoms as tags with their intensity, and what might have caused them.
