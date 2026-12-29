---
unicord: 1
type: template
name: exercise
title: Exercise
summary: Minutes of walking, running, the gym or anything else, against a weekly goal.
icon: heart
version: 3
pack: health
of: tracker
params:
  weekly_goal: {kind: duration, default: "150m", label: Goal}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: Exercise
  icon: heart
  color: orange
  value: {kind: duration, presets: ["15m", "30m", "1h"]}
  fields:
    activity: {kind: choice, options: [walk, run, cycle, swim, gym, yoga, other], open: true, label: Kind}
    distance: {kind: quantity, dimension: length, label: Distance}
    effort: {kind: scale, min: 1, max: 10, label: Effort}
  children:
    sets:
      fields:
        exercise: {kind: text, required: true, label: Exercise}
        weight: {kind: quantity, dimension: mass, unit_keys: true, label: Weight}
        reps: {kind: count, min: 0, label: Reps}
  computed:
    pace: {formula: "value / distance", display: {unit: min/km, format: "m:ss"}, label: Pace}
  goals:
    weekly: [{from: "{{created}}", period: week, at_least: "{{weekly_goal}}"}]
  streak: {enabled: "{{show_streak}}", unit: week, threshold: "goal:weekly", skip: pause, excused: pause, never_miss_twice: true}
  records:
    - {of: sets.weight, best: max, level: row, group_by: sets.exercise, label: Top weight}
  quick_log: [value, activity]
  view: {chart: bars, period: quarter, tile: progress}
examples:
  - "- 07:00 30m activity=walk"
  - '- 18:30 1h activity=run distance="10 km" effort=6'
  - |-
    - 19:00 45m activity=gym
      ```yaml
      sets:
        - {exercise: squat, kg: 80, reps: 5}
        - {exercise: squat, kg: 80, reps: 5}
      ```
panels:
  - {chart: progress, period: week, goal: weekly, label: This week}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, group_by: activity, goal: weekly}
  - {chart: heatmap, period: year, bucket: day}
  - {chart: bars, period: year, bucket: month, compare: same_period_last_year}
  - {chart: table, period: lifetime, stat: records}
---
One line per walk, run, ride, swim, gym session or anything that gets you moving: the minutes and the kind. Distance, effort from 1 to 10, and for strength a row per set with the exercise, the weight (`kg:` or `lb:`) and the reps, are all optional. Any word works as the kind, such as `activity=tennis`.
