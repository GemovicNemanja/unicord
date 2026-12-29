---
unicord: 1
type: dashboard
id: "b018569a-4b0c-422b-8cc2-8d75ff3eda23"
name: cycle
title: Cycle
panels:
  - {label: Cycle day, tracker: cycle, field: cycle_day, chart: number}
  - {label: Next period, tracker: cycle, field: next_start, chart: table}
  - {label: Fertile window (estimate), tracker: cycle, field: fertile, chart: table}
  - {label: Cycle lengths, tracker: cycle, field: cycle_len, where: "start", chart: table, period: year}
  - {label: Period length per cycle, tracker: cycle, field: run, stat: max, where: "period_day", group_by: cycle_start, chart: table, period: year}
---
