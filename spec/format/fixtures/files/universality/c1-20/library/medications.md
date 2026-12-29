---
unicord: 1
type: collection
id: "64a325c3-8507-49a3-8cd2-60fff10ae6db"
name: medications
item_title: Medication
sensitivity: sensitive
item_units: true
fields:
  strength: {kind: quantity, dimension: [mass, count]}
  class: {kind: choice, options: [thyroid, statin, vitamin, mineral, triptan, simple_analgesic, other], open: true}
  after: {kind: link, to: medications, help: "Take at least `gap` after the last dose of this medication"}
  gap: {kind: duration}
  per_day: {kind: count, min: 1, default: 1}
---
