---
unicord: 1
type: tracker
id: "ea9f314f-5660-45f7-bb1f-b6034ec5e5c2"
name: screen-time
title: Screen time
created: 2026-12-01
template: habits/screen-time@1
value: {kind: duration}
fields:
  apps: {kind: map, keys: open, value: {kind: duration}}
polarity: limit
day: {empty: missing}
goals:
  daily: [{from: 2026-12-01, period: day, at_most: "2h"}]
---
The day's total from the phone's report, with time per app.
