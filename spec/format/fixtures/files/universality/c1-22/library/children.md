---
unicord: 1
type: collection
id: "8a067527-fc95-4832-b763-3402f4ad95fe"
name: children
item_title: Child
sensitivity: sensitive
fields:
  weight: {kind: quantity, dimension: mass, unit: kg}
  born: {kind: date}
computed:
  weight_lb: {formula: "convert(weight, 'lb')", precision: 1}
  acet_ml: "lookup(dosing, number(weight_lb), 'medicine_e_ml', by: 'min_lb', interp: 'step')"
  ibu_ml: "lookup(dosing, number(weight_lb), 'medicine_b_ml', by: 'min_lb', interp: 'step')"
  acet_mg: {formula: "acet_ml * 160 mg / 5 mL", unit: mg}
  ibu_mg: {formula: "ibu_ml * 100 mg / 5 mL", unit: mg}
---
