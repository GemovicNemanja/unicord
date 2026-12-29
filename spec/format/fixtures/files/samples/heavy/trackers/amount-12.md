---
unicord: 1
type: tracker
id: "9943a243-69c3-4159-82e8-79c12d4d98ec"
name: amount-12
title: Amount 12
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
