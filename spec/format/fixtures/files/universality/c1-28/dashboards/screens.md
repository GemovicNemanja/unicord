---
unicord: 1
type: dashboard
id: "bc6f8ebd-886d-407f-b21e-ec88803f2ff8"
name: screens
title: Screens
panels:
  - {label: Social vs 60 min, tracker: screen-time, field: social, chart: bars, period: week, goal: social-cap}
  - {label: Phone-free before bed, tracker: sleep, field: prebed_gap, chart: table, period: {rolling: "14d"}, group_by: evening}
  - {label: Screen time, tracker: screen-time, field: total, chart: bars, period: week, stat: mean, compare: previous_period}
  - {label: Screen-free hours, tracker: screen-free, field: dur, chart: number, period: week, stat: sum}
---
