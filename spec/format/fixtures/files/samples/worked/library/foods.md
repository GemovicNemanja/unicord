---
unicord: 1
type: collection
id: "2bf32b35-e179-414f-a6af-fe9e7725e347"
name: foods
title: Foods
template: food/foods@1
item_title: Food
item_units: true
fields:
  brand: {kind: text}
  barcode: {kind: text}
  per: {kind: quantity, dimension: [mass, volume, count], default: "100 g"}
  nutrients: {kind: map, keys: open, unit_suffix: true, value: {kind: quantity, min: 0}}
---
Foods with their values per amount.
