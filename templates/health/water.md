---
unicord: 1
type: template
name: water
title: Water
summary: Each glass or bottle you drink, against a daily goal.
icon: droplet
version: 3
pack: health
of: tracker
params:
  daily_goal: {kind: quantity, unit: mL, min: 1, default: 2000, label: Daily goal}
  other_drinks: {kind: check, default: false, label: Count other drinks too, help: "Tea, juice or milk add to your daily total."}
  caffeine: {kind: check, default: false, label: Track caffeine on its own, help: Coffee and tea are logged apart from water.}
  late_day: {kind: check, default: false, label: "My day starts at 04:00", help: "For late nights: drinks before then count for the day before."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: Water
  icon: droplet
  color: blue
  value: {kind: quantity, dimension: volume, unit: mL}
  fields:
    drink: {kind: choice, options: [water, tea, juice, milk, other], open: true, label: Drink, only_if: "{{other_drinks}}"}
    caffeine: {kind: quantity, unit: mg, label: Caffeine, only_if: "{{caffeine}}"}
  day: {rollover: "04:00", only_if: "{{late_day}}"}
  goals:
    daily: [{from: "{{created}}", period: day, at_least: "{{daily_goal}}"}]
  streak: {enabled: "{{show_streak}}", threshold: "goal:daily", skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: glass, label: Glass, value: "250 mL"}
    - {id: bottle, label: Bottle, value: "500 mL"}
    - {id: tea, label: Tea, value: "250 mL", fields: {drink: tea}, only_if: "{{other_drinks}}"}
  view: {chart: bars, period: month, tile: progress}
examples:
  - "- 07:48 500 mL"
  - "- 12:30 250 mL drink=tea"
panels:
  - {chart: ring, period: day, goal: daily, label: Today}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, goal: daily}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, goal: daily, show: [coverage]}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: caffeine, stat: sum, label: Caffeine a day, only_if: "{{caffeine}}"}
---
Tap Glass (250 mL) or Bottle (500 mL), or write the amount, such as `330 mL`; change the buttons to the containers you use. When other drinks count, tap Tea or write `drink=` to see what you drank; when caffeine is tracked on its own, write it in mg, such as `caffeine=95`. Write down here which drinks count, so every writer counts the same way.
