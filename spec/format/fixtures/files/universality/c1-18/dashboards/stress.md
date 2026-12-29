---
unicord: 1
type: dashboard
id: "74897ef9-cb81-4bec-93ab-fcd0c14e9824"
name: stress
title: Stress
panels:
  - {label: PSS-10, tracker: pss10, field: total, chart: number, period: month, compare: previous_period}
  - {label: PSS history, tracker: pss10, field: total, chart: table, period: year}
  - {label: Daily stress, tracker: stress, field: value, chart: line, period: month}
  - {label: Weekly average, tracker: stress, field: value, stat: mean, chart: bars, period: week}
  - {label: Top stressors, tracker: stress, field: stressors, group_by: stressors, stat: count, chart: bars, period: month}
---
