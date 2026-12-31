---
unicord: 1
type: template
name: weight
title: Weight
summary: Your weight when you weigh in, with a smooth trend that one heavy morning barely moves.
icon: scale
version: 5
pack: health
of: tracker
params:
  unit: {kind: choice, options: [kg, lb], default: kg, label: Unit}
  goal_weight: {kind: quantity, dimension: dimensionless, min: 1, required: false, label: Goal weight, help: "In your unit. Leave empty for no goal."}
  direction: {kind: choice, options: [down, up, near], labels: {down: Going down, up: Going up, near: Staying near it}, default: down, label: Toward it}
  band: {kind: quantity, dimension: dimensionless, min: 0.1, default: 2, label: Within, help: "How far either side of it still counts, in your unit."}
  body_fat: {kind: check, default: false, label: Body fat, help: "In %, if your scale shows it."}
  measurements: {kind: check, default: false, label: Measurements once a month, help: "Waist, hips and chest."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
ask_if:
  direction: "{{goal_weight}}"
  band: "{{direction}} == near"
tracker:
  title: Weight
  icon: scale
  color: blue
  value: {kind: quantity, dimension: mass, unit: "{{unit}}"}
  fields:
    body_fat: {kind: quantity, dimension: dimensionless, label: Body fat %, only_if: "{{body_fat}}"}
    waist: {kind: quantity, dimension: length, label: Waist, only_if: "{{measurements}}"}
    hips: {kind: quantity, dimension: length, label: Hips, only_if: "{{measurements}}"}
    chest: {kind: quantity, dimension: length, label: Chest, only_if: "{{measurements}}"}
  stock_flow: stock
  aggregate: first
  metrics:
    trend: {level: day, formula: "ema(value, alpha: 0.1)", precision: 1, label: Trend}
    weekly_rate: {formula: "rate(trend, 28) * 7", precision: 2, label: Change a week}
  goals:
    target:
      - {from: "{{created}}", period: day, at_most: "{{goal_weight}}", only_if: "{{direction}} == down"}
      - {from: "{{created}}", period: day, at_least: "{{goal_weight}}", only_if: "{{direction}} == up"}
      - {from: "{{created}}", period: day, between: ["= {{goal_weight}} - {{band}}", "= {{goal_weight}} + {{band}}"], only_if: "{{direction}} == near"}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  view: {chart: line, period: quarter, trend: trend}
examples:
  - "- 07:05 81.4 kg"
  - '- 07:10 81.1 kg body_fat=22 waist="84 cm"'
panels:
  - {chart: line, period: {rolling: "90d"}, bucket: day, trend: trend, show: [coverage]}
  - {chart: number, period: {rolling: "28d"}, field: weekly_rate}
  - {chart: line, period: lifetime, bucket: week, field: trend}
  - {chart: line, period: {rolling: "90d"}, bucket: day, trend: trend, goal: target, label: Toward your goal, only_if: "{{goal_weight}}"}
---
Weigh in when you like, best at the same time, such as each morning before breakfast; the first weigh-in of a day is the day's. The trend follows the weigh-ins slowly, about a ten-day average, so a single morning barely moves it. Body fat and measurements, when you turn them on, are optional on each weigh-in; monthly is enough. A goal is optional too: with one, say whether you are going down to it, up to it, or staying near it within a range either side, and a day counts by the first weigh-in. Add or change it here when you have one.
