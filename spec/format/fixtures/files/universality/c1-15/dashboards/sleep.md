---
unicord: 1
type: dashboard
id: "eea74b99-934b-40aa-adcc-9cba8ffac341"
name: sleep
title: Sleep
panels:
  - {label: Nights, tracker: sleep-diary, chart: table, period: week}
  - {label: Total sleep, tracker: sleep-diary, field: tst, chart: line, period: month, goal: seven}
  - {label: Nights with 7 h+, tracker: sleep-diary, stat: count, where: "seven_plus", chart: number, period: week}
  - {label: Average lights out, tracker: sleep-diary, field: lights_avg, chart: number, period: week}
  - {label: Late on work nights, tracker: sleep-diary, stat: count, where: "late", chart: number, period: week}
---
