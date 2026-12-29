---
unicord: 1
type: dashboard
id: "cd52058f-a4c5-4be0-b8d1-deed647d0d3d"
name: running
title: Running
panels:
  - {formula: "@running[all].dist", chart: bars, period: week, window: 8, compare: previous_period, label: Weekly km}
  - {tracker: running, field: jump, chart: number, period: week, label: Jump vs last week}
  - {tracker: running, field: shoe_km, chart: bars, label: Km per shoe}
  - {tracker: running, chart: progress, goal: retire, show: [remaining], label: Shoes}
  - {tracker: running, field: pace, chart: line, period: month, label: Pace}
---
