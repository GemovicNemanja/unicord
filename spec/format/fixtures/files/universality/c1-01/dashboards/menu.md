---
unicord: 1
type: dashboard
id: "ac725b4e-b176-4247-a4e9-b5fd97b5f928"
name: menu
title: Steps
panels:
  - {tracker: steps, field: value, chart: progress, period: day, goal: daily, show: [streak, remaining], label: Steps today}
  - {tracker: steps, field: value, chart: bars, period: day, window: 7, goal: daily, label: Last 7 days}
  - {tracker: steps, field: value, chart: number, period: week, compare: previous_period, label: This week}
  - {tracker: steps, field: daily_avg, chart: number, period: week, label: Daily average}
  - {tracker: steps, field: met_days, chart: number, period: week, label: Days met}
  - {tracker: steps, field: value, chart: strip, period: week, label: Streak strip}
---
