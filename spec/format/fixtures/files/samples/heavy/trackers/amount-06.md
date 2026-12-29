---
unicord: 1
type: tracker
id: "dbc1b725-0477-4ab1-9215-99ff476b7cc7"
name: amount-06
title: Amount 06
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
