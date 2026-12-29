---
unicord: 1
type: collection
id: "365ceaa1-66e1-4bdd-b09e-8e77942f768c"
name: skincare
item_title: Product
fields:
  step: {kind: choice, options: [cleanser, vitamin_c, moisturiser, spf, retinol, exfoliant], required: true}
  pao_months: {kind: count, min: 1, label: Period after opening (months)}
  size: {kind: quantity, dimension: volume, unit: mL}
  per_use: {kind: quantity, dimension: volume, unit: mL}
---
