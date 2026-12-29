---
unicord: 1
type: dashboard
id: "ad631e37-ebae-4840-a4ea-6e2e60077c5f"
name: measurements
title: Body measurements
panels:
  - {tracker: measurements, chart: table, period: month, window: 2, label: This month vs last}
  - {tracker: measurements, field: bf, chart: line, period: year, label: Body fat trend}
  - {tracker: measurements, field: whtr, chart: line, period: year, label: Waist-to-height}
  - {tracker: measurements, field: arm_diff, chart: bars, period: year, label: Left-right}
---
