---
unicord: 1
type: tracker
id: "0ea8fb3b-40ea-4cdb-b7e6-1090a3ce809b"
name: amount-14
title: Amount 14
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
