---
unicord: 1
type: template
name: weight
title: Weight
summary: Your weigh-ins and a smoothed trend, so one heavy morning doesn’t swing it. A goal is optional.
icon: scale
version: 6
pack: health
of: tracker
params:
  unit: {kind: choice, options: [kg, lb], default: kg, label: Unit}
  goal_weight: {kind: quantity, dimension: dimensionless, min: 1, required: false, label: Goal weight, help: "In your unit. Leave empty for no goal."}
  direction: {kind: choice, options: [down, up, near], labels: {down: Going down, up: Going up, near: Staying near it}, default: down, label: Toward it}
  band: {kind: quantity, dimension: dimensionless, min: 0.1, default: 2, label: Within, help: "How far either side of it still counts, in your unit."}
  body_fat: {kind: check, default: false, label: Body fat, help: "A percentage with each weigh-in, as your scale shows it."}
  measurements: {kind: check, default: false, label: Measurements once a month, help: "Waist and hips in cm. Each gets its own chart."}
  more_measurements: {kind: check, default: false, label: More measurements, help: "Neck, upper arm, thigh and calf too."}
  reach_date: {kind: check, default: false, label: When I’d reach my goal, help: "A date worked out from the last 4 weeks of the trend. Blank while the trend moves away from the goal."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
ask_if:
  direction: "{{goal_weight}}"
  band: "{{direction}} == near"
  more_measurements: "{{measurements}}"
  reach_date: "{{goal_weight}} and {{direction}} != near"
tracker:
  title: Weight
  icon: scale
  color: blue
  value: {kind: quantity, dimension: mass, unit: "{{unit}}"}
  fields:
    body_fat: {kind: quantity, dimension: dimensionless, label: Body fat %, only_if: "{{body_fat}}"}
    waist: {kind: quantity, unit: cm, label: Waist, only_if: "{{measurements}}"}
    hips: {kind: quantity, unit: cm, label: Hips, only_if: "{{measurements}}"}
    neck: {kind: quantity, unit: cm, label: Neck, only_if: "{{more_measurements}}"}
    upper_arm: {kind: quantity, unit: cm, label: Upper arm, only_if: "{{more_measurements}}"}
    thigh: {kind: quantity, unit: cm, label: Thigh, only_if: "{{more_measurements}}"}
    calf: {kind: quantity, unit: cm, label: Calf, only_if: "{{more_measurements}}"}
  stock_flow: stock
  aggregate: first
  metrics:
    trend: {level: day, formula: "ema(value, alpha: 0.1)", precision: 1, label: Trend}
    weekly_rate: {formula: "rate(trend, 28) * 7", precision: 2, label: Change a week}
    reach_by: {level: now, formula: "eta(trend, {{goal_weight}}, 28)", label: When I’d reach my goal, only_if: "{{reach_date}}"}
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
  - {chart: number, period: day, field: reach_by, label: When I’d reach my goal, only_if: "{{reach_date}}"}
  - {chart: line, period: {rolling: "90d"}, bucket: day, field: body_fat, show: [coverage], label: Body fat, only_if: "{{body_fat}}"}
  - {chart: line, period: {rolling: "180d"}, bucket: month, field: waist, label: Waist, only_if: "{{measurements}}"}
  - {chart: line, period: {rolling: "180d"}, bucket: month, field: hips, label: Hips, only_if: "{{measurements}}"}
  - {chart: line, period: {rolling: "180d"}, bucket: month, field: neck, label: Neck, only_if: "{{more_measurements}}"}
  - {chart: line, period: {rolling: "180d"}, bucket: month, field: upper_arm, label: Upper arm, only_if: "{{more_measurements}}"}
  - {chart: line, period: {rolling: "180d"}, bucket: month, field: thigh, label: Thigh, only_if: "{{more_measurements}}"}
  - {chart: line, period: {rolling: "180d"}, bucket: month, field: calf, label: Calf, only_if: "{{more_measurements}}"}
---
Weigh in when you like, best at the same time, such as each morning before breakfast; the first weigh-in of a day is the day's. The trend follows the weigh-ins slowly, about a ten-day average, so a single morning barely moves it. Body fat and measurements, when you turn them on, are optional on each weigh-in; monthly is enough, and each gets its own chart. Waist and hips come first, and More measurements adds neck, upper arm, thigh and calf. Measurements are kept in cm; one written in inches, such as `waist="33 in"`, is converted. A goal is optional too: with one, say whether you are going down to it, up to it, or staying near it within a range either side, and a day counts by the first weigh-in. Going down or up, "When I’d reach my goal" works out a date from how far the trend moved over the last 4 weeks; it stays blank while the trend moves away from the goal or has less than 4 weeks behind it. Add or change the goal here when you have one.
