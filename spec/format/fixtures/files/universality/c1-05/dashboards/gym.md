---
unicord: 1
type: dashboard
id: "89d3fc52-03ee-4dec-9adc-5e98ed148bd0"
name: gym
title: Gym
panels:
  - {tracker: gym, field: exercises.sets.vol, stat: sum, group_by: exercises.ex, chart: bars, period: day, label: Volume per exercise}
  - {tracker: gym, field: exercises.sets.vol, where: "exercises.ex == 'bench-press'", stat: sum, chart: bars, period: week, compare: previous_period, label: Bench volume vs last week}
  - {tracker: gym, field: exercises.sets.e1rm, where: "exercises.ex == 'bench-press'", chart: line, period: month, label: Bench e1RM}
  - {tracker: gym, field: exercises.sets, stat: count, where: "hard", group_by: {path: exercises.ex.muscles, weight: value}, chart: bars, period: week, label: Hard sets per muscle}
---
