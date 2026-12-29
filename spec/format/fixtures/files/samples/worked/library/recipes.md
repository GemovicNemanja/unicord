---
unicord: 1
type: collection
id: "abcafe89-fb4c-4988-9b81-5e8cc7913e71"
name: recipes
title: Recipes
template: food/recipes@1
item_title: Recipe
item_units: true
fields:
  per: {kind: quantity, dimension: [mass, volume, count], default: "1 serving"}
  nutrients: {kind: map, keys: open, unit_suffix: true, value: {kind: quantity, min: 0}}
units: {serving: {dimension: count}}
---
Recipes, each with its values per serving.
