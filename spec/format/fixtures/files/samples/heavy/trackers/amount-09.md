---
unicord: 1
type: tracker
id: "ee0fc438-0ee6-43bd-ab6d-9ff5c8c00b41"
name: amount-09
title: Amount 09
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
