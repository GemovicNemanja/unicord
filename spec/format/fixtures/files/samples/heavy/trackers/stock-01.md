---
unicord: 1
type: tracker
id: "db177f92-b245-459f-b4ed-e20402e87026"
name: stock-01
title: Stock 01
created: 2022-07-31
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
