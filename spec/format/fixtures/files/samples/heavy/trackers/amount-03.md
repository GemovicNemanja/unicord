---
unicord: 1
type: tracker
id: "ecaecb88-ba7e-4e06-ab4b-da13c9dcd6f5"
name: amount-03
title: Amount 03
created: 2021-12-16
value: {kind: quantity, dimension: length, unit: km}
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  weekly: [{from: 2021-12-16, period: week, at_least: 20}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
