---
unicord: 1
type: tracker
id: "1dc92bc1-5d13-4020-ae58-06c0a709c38c"
name: spending
title: Spending
created: 2026-12-01
template: money/spending@1
value: {kind: quantity, dimension: currency, unit: EUR}
fields:
  category: {kind: choice, options: [groceries, eating_out, transport, housing, health, fun, gifts, other], open: true}
  merchant: {kind: text}
  account: {kind: link, to: accounts}
polarity: limit
day: {empty: zero}
goals:
  eating-out: [{from: 2026-12-01, period: month, where: "category == 'eating_out'", at_most: 250}]
---
Every purchase, in the currency it was paid in.
