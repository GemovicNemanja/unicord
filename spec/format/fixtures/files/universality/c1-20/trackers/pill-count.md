---
unicord: 1
type: tracker
id: "8cc7e871-1676-43d1-ac49-05edd2556505"
name: pill-count
title: Pills on hand
sensitivity: sensitive
value: {kind: count, min: 0}
fields:
  med: {kind: link, to: medications, positional: true, required: true}
partition_by: med
stock_flow: stock
aggregate: last
---
