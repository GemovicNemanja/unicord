---
unicord: 1
type: tracker
id: "6ccc8352-c16f-4e45-8c42-ec485ae33fb0"
name: oil-change
title: Oil change
created: 2026-12-01
template: home-and-things/oil-change@1
fields:
  car: {kind: link, to: vehicles, positional: true, required: true}
  odometer: {kind: quantity, unit: km}
  shop: {kind: text}
  cost: {kind: quantity, dimension: currency, unit: EUR}
partition_by: car
schedule:
  - from: 2026-01-01
    after_last_days: 365
    or_usage: {path: "@fuel.odometer", every: "10000 km"}
---
Every oil change.
