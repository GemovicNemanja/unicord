---
unicord: 1
type: tracker
id: "a372ec15-6765-4b2e-a1fc-69154ba47376"
name: amount-02
title: Amount 02
created: 2021-12-16
value: {kind: quantity, dimension: mass, unit: g}
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  weekly: [{from: 2021-12-16, period: week, at_least: 500}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
