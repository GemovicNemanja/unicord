---
unicord: 1
type: dashboard
id: "fa5e64a5-a734-4898-b03b-161daa57b5b8"
name: body
title: Body
panels:
  - {label: RHR vs baseline, tracker: morning-hr, field: rhr_used, chart: line, period: month, goal: rhr-band}
  - {label: HRV vs baseline, tracker: morning-hr, field: hrv_used, chart: line, period: month, goal: hrv-band}
  - {label: Today, tracker: morning-hr, field: rhr_delta, chart: number, period: day}
  - {label: HRV change, tracker: morning-hr, field: hrv_change, chart: number, period: day}
  - {label: Flag, tracker: morning-hr, field: flag, chart: table, period: week}
---
