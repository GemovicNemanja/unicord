---
unicord: 1
type: tracker
id: "0ffa073e-b3c6-4452-9892-011b245e648f"
name: watering
title: Watering
created: 2026-11-01
template: home-and-things/watering@1
fields:
  plant: {kind: link, to: plants, positional: true, required: true}
  amount: {kind: quantity, dimension: volume, unit: mL}
  fed: {kind: check, default: false}
partition_by: plant
schedule:
  - from: 2026-11-01
    after_last_days: "= plant.water_every_days"
    due_window_days: 2
---
Each plant watered, with how much.
