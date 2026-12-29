---
unicord: 1
type: tracker
id: "69fba89f-4d56-45a3-8ddb-24818e904a0c"
name: calories
title: Calories
value: {kind: choice, options: [breakfast, lunch, snack, dinner]}
fields:
  quick: {kind: quantity, unit: kcal, min: 0, label: Quick add}
children:
  items:
    valid: "food != null or name != null"
    fields:
      food: {kind: link, to: foods}
      name: {kind: text}
      amount: {kind: quantity, dimension: [mass, volume], unit_keys: true, units_from: food}
      kcal: {kind: quantity, unit: kcal, min: 0, snapshot: {from: food, field: kcal, scale: "amount / food.per"}}
day: {rollover: "00:00"}
computed:
  total: {formula: "coalesce(sum(items.kcal), 0 kcal) + coalesce(quick, 0 kcal)", unit: kcal, precision: 1}
aggregate: {total: sum}
primary: total
polarity: limit
metrics:
  trained: {level: day, formula: "count(entries(@strength)) > 0"}
  target: {level: day, unit: kcal, formula: "if(trained or (bucket_open() and is_due(@strength, bucket_start())), 2300 kcal, 1900 kcal)"}
  left: {level: day, formula: "target - coalesce(sum(total), 0 kcal)", unit: kcal, precision: 0}
  budget: {formula: "sum(target)", unit: kcal}
  eaten: {formula: "sum(total)", unit: kcal, precision: 1}
  under: {formula: "budget - eaten", unit: kcal, precision: 0}
goals:
  daily: [{from: 2026-12-07, period: day, field: total, at_most: "= target"}]
actions:
  - {id: same-breakfast, label: Same breakfast, repeat: {last: true, where: "value == 'breakfast'"}}
---
