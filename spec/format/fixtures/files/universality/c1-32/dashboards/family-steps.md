---
unicord: 1
type: dashboard
id: "c0e979de-20d7-47b5-8826-7887001fe86f"
name: family-steps
title: Family steps
panels:
  - {label: Leaderboard (points), tracker: family-steps, field: points, chart: bars, period: week, group_by: person, stat: sum}
  - {label: Points per day, tracker: family-steps, field: points, chart: table, period: week, group_by: person}
  - {label: Rank, tracker: family-steps, field: rank, chart: table, period: week}
  - {label: Points to take the lead, tracker: family-steps, field: to_lead, chart: table, period: week}
  - {label: Final through, tracker: family-steps, field: final_through, chart: table}
---
