---
unicord: 1
type: tracker
id: "2af42559-3230-4b43-8115-c83c8870d679"
name: amount-11
title: Amount 11
created: 2021-12-16
log_period: year
value: {kind: quantity, dimension: mass, unit: g}
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  weekly: [{from: 2021-12-16, period: week, at_least: 500}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
