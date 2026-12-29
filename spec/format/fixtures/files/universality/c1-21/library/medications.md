---
unicord: 1
type: collection
id: "5f85b635-13e0-4290-ae06-4b44d20133d9"
name: medications
item_title: Medication
sensitivity: sensitive
item_units: true
fields:
  strength: {kind: quantity, dimension: [mass, count]}
  class: {kind: choice, options: [thyroid, statin, vitamin, mineral, triptan, simple_analgesic, other], open: true}
  repeat_after: {kind: duration}
  max_24h: {kind: quantity, dimension: mass}
---
