---
unicord: 1
type: tracker
id: "45ab0121-f448-4d71-b8bc-6165273521ee"
name: macros
title: Macros
value: {kind: choice, options: [breakfast, lunch, dinner, snack, shake]}
fields:
  p: {kind: quantity, unit: g, min: 0, label: Protein}
  c: {kind: quantity, unit: g, min: 0, label: Carbs}
  f: {kind: quantity, unit: g, min: 0, label: Fat}
  fibre: {kind: quantity, unit: g, min: 0}
  sodium: {kind: quantity, unit: mg, min: 0}
children:
  items:
    fields:
      food: {kind: link, to: foods}
      amount: {kind: quantity, dimension: [mass, volume, count], unit_keys: true, units_from: food}
      nutrients: {kind: map, keys: open, unit_suffix: true, value: {kind: quantity, min: 0}, snapshot: {from: food, field: nutrients, scale: "amount / food.per"}}
define:
  "carb_target(kcal_t, p_t, f_t)": "(kcal_t - p_t * 4 kcal/g - f_t * 9 kcal/g) / (4 kcal/g)"
  "fat_target(kcal_t)": "0.25 * kcal_t / (9 kcal/g)"
computed:
  protein: {formula: "coalesce(sum(items.nutrients.protein_g), p)", unit: g}
  carbs: {formula: "coalesce(sum(items.nutrients.carbs_g), c)", unit: g}
  fat: {formula: "coalesce(sum(items.nutrients.fat_g), f)", unit: g}
  kcal: {formula: "4 kcal/g * protein + 4 kcal/g * carbs + 9 kcal/g * fat", unit: kcal}
aggregate: {protein: sum, carbs: sum, fat: sum, kcal: sum, fibre: sum, sodium: sum}
primary: protein
metrics:
  avg_weight: {level: day, formula: "mean(@weight, 7)", unit: kg, precision: 1}
  protein_t: {level: day, formula: "2.0 g/kg * mean(@weight, 7)", unit: g, precision: 0}
  fat_t: {level: day, formula: "fat_target(2600 kcal)", unit: g, precision: 1}
  carb_t: {level: day, formula: "carb_target(2600 kcal, protein_t, fat_t)", unit: g, precision: 1}
  carbs_left: {level: day, formula: "carb_t - sum(carbs)", unit: g, precision: 1}
  p_share: {level: day, formula: "4 kcal/g * sum(protein) / sum(kcal)", unit: "%", precision: 1}
  c_share: {level: day, formula: "4 kcal/g * sum(carbs) / sum(kcal)", unit: "%", precision: 1}
  f_share: {level: day, formula: "9 kcal/g * sum(fat) / sum(kcal)", unit: "%", precision: 1}
goals:
  protein: [{from: 2026-12-01, period: day, field: protein, at_least: "= 2.0 g/kg * mean(@weight, 7)"}]
  fat: [{from: 2026-12-01, period: day, field: fat, between: ["= 0.9 * fat_target(2600 kcal)", "= 1.1 * fat_target(2600 kcal)"]}]
  carbs: [{from: 2026-12-01, period: day, field: carbs, at_most: "= carb_target(2600 kcal, 2.0 g/kg * mean(@weight, 7), fat_target(2600 kcal))"}]
  fibre: [{from: 2026-12-01, period: day, field: fibre, at_least: "= 14 g * 2600 kcal / 1000 kcal"}]
  sodium: [{from: 2026-12-01, period: day, field: sodium, at_most: "2300 mg"}]
---
