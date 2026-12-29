---
unicord: 1
type: dashboard
id: "cf397c9f-450b-4da7-b0fe-90b75a956246"
name: classes
title: Classes
panels:
  - {tracker: classes, field: credits_left, chart: number, label: Credits left}
  - {tracker: classes, field: days_to_expiry, chart: number, label: Expires in}
  - {tracker: classes, field: in_time, chart: table, label: On pace to use them}
  - {tracker: classes, chart: progress, period: week, goal: weekly, label: Attended this week}
  - {tracker: classes, field: cost_per_class, chart: number, label: Cost per class}
  - {tracker: classes, chart: table, where: "credit == 1 and value != 'attended'", period: lifetime, label: Burned credits}
---
