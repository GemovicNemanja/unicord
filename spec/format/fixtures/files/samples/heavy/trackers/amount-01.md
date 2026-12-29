---
unicord: 1
type: tracker
id: "ac73b398-3e2d-4529-9b1e-f98ddbdcd733"
name: amount-01
title: Amount 01
created: 2021-12-16
value: {kind: quantity, dimension: volume, unit: mL, presets: ["250 mL", "500 mL"]}
computed:
  rank: "rank_desc(recent(each(entries), 1000).value, value)"
  low_ten: "mean(slice(sort(recent(each(entries), 1000).value), 1, 10))"
  step: "value - prev(value)"
metrics:
  trend: {level: day, formula: "sma(value, 7)"}
  since_last: {level: now, formula: "since(@self)"}
goals:
  daily: [{from: 2021-12-16, period: day, at_least: 1500}]
view: {chart: bars, period: week}
---
A generated tracker of the heavy corpus.
