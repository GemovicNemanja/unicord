---
unicord: 1
type: tracker
id: "dd7c4352-2231-48be-a8e7-f5a3b215cdae"
name: amount-04
title: Amount 04
created: 2021-12-16
value: {kind: quantity, dimension: volume, unit: mL, presets: ["250 mL", "500 mL"]}
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  daily: [{from: 2021-12-16, period: day, at_least: 1500}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
