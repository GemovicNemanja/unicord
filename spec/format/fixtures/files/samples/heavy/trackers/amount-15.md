---
unicord: 1
type: tracker
id: "feb2c303-d743-4dda-88e6-0d0cc6babff9"
name: amount-15
title: Amount 15
created: 2021-12-16
log_period: year
value: {kind: quantity, dimension: length, unit: km}
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  weekly: [{from: 2021-12-16, period: week, at_least: 20}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
