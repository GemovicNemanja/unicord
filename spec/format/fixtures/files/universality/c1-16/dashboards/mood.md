---
unicord: 1
type: dashboard
id: "a5ee2cab-6c29-4c39-ad27-1f4603c78cf5"
name: mood
title: Mood
panels:
  - {label: Year in mood, tracker: mood, field: value, stat: mean, chart: heatmap, period: year}
  - {label: Mood by time of day, tracker: mood, field: value, stat: mean, chart: bars, group_by: {expr: "slot"}, period: month}
  - {label: Morning mood, tracker: mood, field: value, stat: mean, where: "slot == 'morning'", chart: number, period: week}
  - {label: Exercise days vs not, tracker: mood, field: exercise_note, chart: table, period: month}
  - {label: Top tags, tracker: mood, field: activities, stat: count, chart: bars, group_by: activities, period: month}
---
