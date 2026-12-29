---
unicord: 1
type: dashboard
id: "678e7991-7d47-4ab5-9d72-aab08e6140fb"
name: blood-pressure
title: Blood pressure
panels:
  - {label: Protocol average (days 2-7), tracker: blood-pressure, field: protocol_sys, chart: number, period: {from: 2026-12-07, to: 2026-12-13}}
  - {label: Diastolic, tracker: blood-pressure, field: protocol_dia, chart: number, period: {from: 2026-12-07, to: 2026-12-13}}
  - {label: Category, tracker: blood-pressure, field: category, chart: table, period: {from: 2026-12-07, to: 2026-12-13}}
  - {label: At or above 135/85, tracker: blood-pressure, field: above_home, chart: table, period: {from: 2026-12-07, to: 2026-12-13}}
  - {label: Morning vs evening, tracker: blood-pressure, field: sys, group_by: session, stat: mean, chart: bars, period: {from: 2026-12-08, to: 2026-12-13}}
  - {label: Readings for the doctor, tracker: blood-pressure, chart: table, period: {from: 2026-12-07, to: 2026-12-13}}
---
