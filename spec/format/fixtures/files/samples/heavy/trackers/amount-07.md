---
unicord: 1
type: tracker
id: "e433d8e6-af35-4889-bf0f-99eb4cb07577"
name: amount-07
title: Amount 07
created: 2021-12-16
log_period: year
value: {kind: quantity, dimension: volume, unit: mL, presets: ["250 mL", "500 mL"]}
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  daily: [{from: 2021-12-16, period: day, at_least: 1500}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
