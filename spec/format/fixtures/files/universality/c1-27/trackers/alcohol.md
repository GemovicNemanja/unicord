---
unicord: 1
type: tracker
id: "bc2cb78f-0546-4471-9dcc-e64fa8963abc"
name: alcohol
title: Alcohol
sensitivity: sensitive
value: {kind: quantity, dimension: volume, unit: mL, label: Volume}
fields:
  abv: {kind: quantity, unit: "%", min: 0, max: 100, required: true}
  qty: {kind: count, min: 1, default: 1, label: How many}
  price: {kind: quantity, dimension: currency, unit: GBP, label: Price each}
  drink: {kind: choice, options: [lager, ipa, cider, wine, red, white, spirit, whisky], open: true}
  venue: {kind: choice, options: [pub, home, restaurant, friends], open: true}
define:
  "uk_units(v, a, n)": "v * a * n / 10 mL"
computed:
  units: {formula: "uk_units(value, abv, qty)", precision: 2, aggregate: sum, label: UK units}
  spend: {formula: "price * qty", unit: GBP}
primary: units
polarity: limit
day: {empty: zero}
week_start: mon
metrics:
  ethanol: {formula: "sum(units) * 8 g", unit: g, precision: 1}
  us_drinks: {formula: "sum(units) * 8 g / 14 g", precision: 1}
  over: {formula: "max(sum(units) - 14, 0)", precision: 2}
  tonight: {level: now, period: day, formula: "sum(units)", precision: 2}
goals:
  weekly: [{from: 2026-12-07, period: week, field: units, at_most: 14, warn_at: 0.8}]
  session: [{from: 2026-12-07, period: day, field: units, at_most: 8}]
  dry-day: [{from: 2026-12-07, period: day, field: units, at_most: 0}]
  dry-days: [{from: 2026-12-07, period: week, measure: days, days_meeting: dry-day, at_least: 3}]
rules:
  - {id: binge, when: "tonight > 8", then: notify, say: "{tonight} units tonight, over 8"}
widget_controls: none
---
