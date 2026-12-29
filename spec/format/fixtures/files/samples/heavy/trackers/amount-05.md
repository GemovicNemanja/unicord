---
unicord: 1
type: tracker
id: "a45cc9c9-a4b0-41dc-8522-f0df7371d072"
name: amount-05
title: Amount 05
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
