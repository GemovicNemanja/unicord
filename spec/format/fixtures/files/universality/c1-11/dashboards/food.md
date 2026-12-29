---
unicord: 1
type: dashboard
id: "ff9b2a21-9e96-4e8a-9b98-a6489a6eac9f"
name: food
title: Food
panels:
  - {label: Calories left today, tracker: calories, field: left, chart: number, period: day, size: m}
  - {label: Training day, tracker: calories, field: target, chart: number, period: day, size: s}
  - {label: Meals today, tracker: calories, field: total, chart: table, period: day}
  - {label: Week budget vs eaten, tracker: calories, field: under, chart: number, period: week}
  - {label: Daily calories, tracker: calories, field: total, chart: bars, period: week, goal: daily}
---
