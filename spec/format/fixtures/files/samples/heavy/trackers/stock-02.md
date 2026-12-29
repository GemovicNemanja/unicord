---
unicord: 1
type: tracker
id: "99c4d19a-372a-4133-9a65-b40b97fa2c74"
name: stock-02
title: Stock 02
created: 2022-09-06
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
