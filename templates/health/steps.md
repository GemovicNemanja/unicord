---
unicord: 1
type: template
name: steps
title: Steps
summary: Your daily step count against a goal of steps a day.
icon: trendUp
version: 2
pack: health
of: tracker
params:
  daily_goal: {kind: count, min: 1, default: 8000, label: Daily goal}
  distance: {kind: check, default: false, label: Distance walked, help: "Kilometres or miles, next to the steps."}
  active_minutes: {kind: check, default: false, label: Active minutes, help: "Minutes you were active, as your device counts them."}
  judge_by_week: {kind: check, default: false, label: Judge by the week, help: "Count the week against 7 × your daily goal, for weekend walkers."}
  week_goal: {kind: count, min: 1, default: 56000, label: Week goal, help: "Steps a week: 56,000 is 7 days at 8,000."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Days in a row the goal was met, next to its row in the menu."}
ask_if:
  week_goal: "{{judge_by_week}}"
tracker:
  title: Steps
  icon: trendUp
  color: green
  value: {kind: count, unit: steps, min: 0, label: Steps}
  fields:
    distance: {kind: quantity, dimension: length, unit: km, min: 0, aggregate: max, label: Distance, only_if: "{{distance}}"}
    active: {kind: duration, aggregate: max, label: Active minutes, only_if: "{{active_minutes}}"}
  units:
    steps: {dimension: count, label: steps}
  aggregate:
    value: {day: max, period: sum}
  metrics:
    day_steps: {level: day, formula: "value", label: Steps}
    week_steps: {formula: "sum(day_steps)", label: Steps a week}
    days_met: {formula: "count(day_steps >= {{daily_goal}} steps)", label: "Days at {{daily_goal}} steps or more"}
  goals:
    daily: [{from: "{{created}}", period: day, at_least: "{{daily_goal}}"}]
    weekly: [{from: "{{created}}", period: week, at_least: "{{week_goal}}", only_if: "{{judge_by_week}}"}]
  streak: {enabled: "{{show_streak}}", threshold: "goal:daily", skip: pause, excused: pause, never_miss_twice: true}
  view: {chart: bars, period: month, tile: progress}
examples:
  - "- 12:40 6240"
  - "- 21:40 10230 distance=7.4 active=52m"
panels:
  - {chart: ring, period: day, goal: daily, label: Today, only_if: "!{{judge_by_week}}"}
  - {chart: ring, period: week, goal: weekly, label: This week, only_if: "{{judge_by_week}}"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, goal: daily, only_if: "!{{judge_by_week}}"}
  - {chart: progress, period: week, goal: weekly, label: This week, only_if: "{{judge_by_week}}"}
  - {chart: number, period: {rolling: "30d"}, field: days_met, show: [coverage], label: "Days at {{daily_goal}} steps or more in the last 30"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, goal: daily, show: [coverage]}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: week_steps, show: [coverage], label: Steps a week}
  - {chart: bars, period: month, window: 6, bucket: month, field: days_met, show: [coverage], label: "Days at {{daily_goal}} steps or more, by month"}
---
Write the step count your phone or watch shows, such as `6240`, as often as you like: the day counts its highest reading, so a later reading replaces an earlier one and nothing is counted twice. A day with no entry is left out, never counted as zero. With distance walked, add it in kilometres or miles, such as `distance=7.4` or `distance="4.6 mi"`; with active minutes, add them as your device counts them, such as `active=52m`. Both take the day's highest reading too. A week's steps add up each day's count. Judge by the week counts the week's steps against a week goal, 7 × the daily goal, so a long walk at the weekend makes up for a quiet weekday; the daily goal still shows for today.
