---
unicord: 1
type: tracker
id: "304f2589-7d81-444f-855d-ca50770261e6"
name: mood
title: Mood
created: 2026-12-01
template: body/mood@1
sensitivity: sensitive
fields:
  valence: {kind: scale, min: -3, max: 3, labels: [awful, bad, low, neutral, ok, good, great]}
  energy: {kind: scale, min: 1, max: 5, labels: [drained, low, ok, good, wired]}
  anxiety: {kind: scale, min: 0, max: 10}
entry_tags: {groups: {context: [work, home, social, outside, alone]}, open: true}
primary: valence
quick_log: [valence, energy, anxiety]
actions:
  - {id: good, label: Good, fields: {valence: 2}}
  - {id: meh, label: Meh, fields: {valence: 0}}
  - {id: bad, label: Bad, fields: {valence: -2}}
---
How I feel, a few times a day.
