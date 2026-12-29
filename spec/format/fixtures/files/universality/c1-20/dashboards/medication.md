---
unicord: 1
type: dashboard
id: "e655735d-30af-4903-b069-037f5d0194c4"
name: medication
title: Medication
panels:
  - {label: Today, tracker: medication, chart: table, period: day}
  - {label: Adherence, tracker: medication, field: adherence, chart: number, period: week}
  - {label: On time, tracker: medication, field: on_time_rate, chart: number, period: week}
  - {label: Pills left, tracker: medication, field: left, group_by: med, chart: table}
---
