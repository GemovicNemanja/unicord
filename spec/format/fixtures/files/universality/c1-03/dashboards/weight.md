---
unicord: 1
type: dashboard
id: "ed096ef9-2d1b-41ab-8ace-43efa99ddee8"
name: weight
title: Weight
panels:
  - {tracker: weight, field: value, chart: line, period: {rolling: "90d"}, trend: trend, label: Weight and trend}
  - {tracker: weight, field: weekly_rate, chart: number, label: Trend change per week}
  - {tracker: weight, field: goal_date, chart: table, label: Reaches 85 kg}
  - {tracker: weight, field: lb, chart: line, period: month, label: In pounds}
---
