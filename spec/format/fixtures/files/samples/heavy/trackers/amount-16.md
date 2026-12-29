---
unicord: 1
type: tracker
id: "369909a1-ccde-4f0d-820c-74c0fe9c55f7"
name: amount-16
title: Amount 16
created: 2021-12-16
log_period: year
value: {kind: quantity, dimension: volume, unit: mL, presets: ["250 mL", "500 mL"]}
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  daily: [{from: 2021-12-16, period: day, at_least: 1500}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
