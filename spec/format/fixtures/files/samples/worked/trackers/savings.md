---
unicord: 1
type: tracker
id: "577fdff7-9912-4d47-ac5b-c2de13d964a7"
name: savings
title: Savings
created: 2026-06-01
template: money/savings@1
value: {kind: quantity, dimension: currency, unit: EUR}
stock_flow: stock
fields:
  account: {kind: link, to: accounts, positional: true, required: true}
partition_by: account
combine: sum_of_lasts
goals:
  emergency-fund: [{from: 2026-06-01, period: lifetime, scope: pooled, measure: value, at_least: 10000, by: 2027-06-30, start_value: 4200}]
metrics:
  monthly_change: "delta(value, 30)"
---
Each account's balance, from its statement.
