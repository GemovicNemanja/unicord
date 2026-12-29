---
unicord: 1
type: collection
id: "d1e8bd3f-d834-4117-8334-f1d1b4cb4da9"
name: foods
item_units: true
fields:
  per: {kind: quantity, dimension: [mass, volume, count], default: "100 g"}
  nutrients: {kind: map, keys: open, unit_suffix: true, value: {kind: quantity, min: 0}}
---
