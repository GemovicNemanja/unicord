---
unicord: 1
type: dashboard
id: "87954f10-5980-4feb-9f65-873a542d62ed"
name: fasting
title: Fasting
panels:
  - {label: Fasts, tracker: fasting, chart: table, period: week}
  - {label: "16 h streak", tracker: fasting, chart: strip, period: month, goal: fast, show: [streak]}
  - {label: Longest fast, tracker: fasting, field: length, stat: max, chart: number, period: lifetime}
  - {label: Average this week, tracker: fasting, field: length, stat: mean, chart: number, period: week}
  - {label: Time to goal, tracker: fasting, field: to_goal, chart: number}
  - {label: "16 h reached at", tracker: fasting, field: goal_at_now, chart: number}
---
