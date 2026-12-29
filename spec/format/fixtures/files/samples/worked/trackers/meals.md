---
unicord: 1
type: tracker
id: "be29103c-a021-4c44-96be-bcc66f0c978e"
name: meals
title: Meals
created: 2026-12-01
template: food/meals@1
value: {kind: choice, options: [breakfast, lunch, dinner, snack]}
children:
  items:
    valid: "food != null or name != null"
    fields:
      food: {kind: link, to: [foods, recipes]}
      name: {kind: text}
      amount: {kind: quantity, dimension: [mass, volume, count], unit_keys: true, units_from: food}
      nutrients:
        kind: map
        keys: open
        unit_suffix: true
        value: {kind: quantity, min: 0}
        snapshot: {from: food, field: nutrients, scale: "amount / food.per"}
computed:
  totals: "sum(items.nutrients)"
primary: totals.energy_kcal
day: {completeness: true}
goals:
  protein: [{from: 2026-12-01, period: day, field: totals.protein_g, at_least: "= 1.6 g/kg * asof(@weight, 7)"}]
  sodium: [{from: 2026-12-01, period: day, field: totals.sodium_mg, at_most: 2300}]
metrics:
  protein_share: {formula: "sum(totals.protein_g) * 4 kcal/g / sum(totals.energy_kcal)", unit: "%"}
actions:
  - {id: same-breakfast, label: Same breakfast, repeat: {last: true, where: "value == 'breakfast'"}}
---
Every meal and snack, one row per food.
