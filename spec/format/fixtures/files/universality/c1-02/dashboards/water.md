---
unicord: 1
type: dashboard
id: "1c39db47-ab85-4375-ad8a-ae5c3a8e840a"
name: water
title: Water
panels:
  - {tracker: water, field: counted, chart: ring, period: day, goal: daily, show: [remaining], label: Water today}
  - {tracker: water, field: counted, chart: bars, period: day, window: 7, goal: daily, label: This week}
  - {tracker: water, chart: table, period: day, label: Drinks today}
---
