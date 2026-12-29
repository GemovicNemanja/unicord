---
unicord: 1
type: dashboard
id: "d144aac8-703d-4af5-b1e6-f813b8a7d872"
name: hiit
title: Home HIIT
panels:
  - {tracker: hiit, chart: progress, period: week, goal: sessions, label: Sessions this week}
  - {tracker: hiit, field: work_time, chart: bars, period: week, stat: sum, label: Work time}
  - {tracker: hiit, field: round_completion, chart: number, period: week, label: Rounds of planned}
  - {tracker: hiit, field: burpees, chart: line, period: month, label: Burpees per session}
  - {tracker: hiit, field: rounds.burpees, group_by: rounds.round_no, chart: line, period: month, "on": [window], label: Burpees per round}
---
