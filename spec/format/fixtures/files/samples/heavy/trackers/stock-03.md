---
unicord: 1
type: tracker
id: "1dde05d9-0996-4955-aa0a-67734605088a"
name: stock-03
title: Stock 03
created: 2021-12-17
log_period: year
value: {kind: quantity, dimension: currency, unit: EUR}
fields:
  holder: {kind: choice, options: [first, second, third], required: true}
stock_flow: stock
partition_by: holder
combine: sum_of_lasts
metrics:
  monthly_change: "delta(value, 30)"
---
A generated tracker of the heavy corpus.
