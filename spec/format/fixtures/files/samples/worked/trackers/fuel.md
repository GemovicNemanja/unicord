---
unicord: 1
type: tracker
id: "c5641c51-4a89-4e65-918a-bf018527bb6d"
name: fuel
title: Fuel
created: 2026-12-01
template: home-and-things/fuel@1
value: {kind: quantity, dimension: volume, unit: L}
fields:
  car: {kind: link, to: vehicles, positional: true, required: true}
  odometer: {kind: position, unit: km, run_by: car}
  price: {kind: quantity, dimension: currency, unit: EUR, label: Total paid}
  full: {kind: check, default: true}
partition_by: car
computed:
  economy: {formula: "if(full, value / odometer.delta, null)", unit: L/100km}
  unit_price: {formula: "price / value", unit: EUR/L}
---
Every fill-up, with the odometer reading.
