---
unicord: 1
type: tracker
id: "ddadaaf9-1298-4d4a-8258-3e10bf395e1d"
name: amount-08
title: Amount 08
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
