---
unicord: 1
type: tracker
id: "0c4403e1-431d-4a33-b519-10c0dc24e833"
name: amount-13
title: Amount 13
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
