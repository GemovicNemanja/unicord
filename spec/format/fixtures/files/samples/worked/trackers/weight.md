---
unicord: 1
type: tracker
id: "d939e540-09d5-4c7f-a5f8-d53812962e47"
name: weight
title: Weight
created: 2026-11-01
template: body/weight@1
value: {kind: quantity, dimension: mass, unit: kg}
stock_flow: stock
aggregate: first
metrics:
  trend: {level: day, formula: "ema(value, alpha: 0.1)", unit: kg, precision: 2}
  weekly_rate: {formula: "rate(trend, 28) * 7", unit: kg}
goals:
  target: [{from: 2026-11-01, period: lifetime, measure: value, value_of: trend, at_most: 76, by: 2027-04-30, start_value: 81.2}]
  pace: [{from: 2026-11-01, period: month, measure: slope, per: week, value_of: trend, between: ["-0.75 kg", "-0.25 kg"]}]
---
One reading a morning, before breakfast.
