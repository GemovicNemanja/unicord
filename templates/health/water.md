---
unicord: 1
type: template
name: water
title: Water
summary: Each glass or bottle you drink, against a daily goal.
icon: droplet
version: 5
pack: health
of: tracker
params:
  unit: {kind: choice, options: [ml, fl_oz], labels: {ml: mL, fl_oz: fl oz}, writes: {ml: mL, fl_oz: fl_oz_us}, default: ml, label: Unit, help: "With fl oz, the buttons become Glass · 8 fl oz and Bottle · 16.9 fl oz, and the goal 64 fl oz."}
  daily_goal: {kind: quantity, unit: mL, min: 1, default: 2000, label: Daily goal}
  daily_goal_oz: {kind: quantity, unit: fl_oz_us, min: 1, default: 64, label: Daily goal}
  other_drinks: {kind: check, default: false, label: Count other drinks, help: "Tea, juice and the like count toward the goal too."}
  caffeine: {kind: check, default: false, label: Count caffeine separately, help: "Coffee and tea in mg as well. If you use Caffeine & alcohol, log coffee there instead."}
  late_day: {kind: check, default: false, label: "My day starts at 04:00", help: Late nights count for the day before.}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it."}
ask_if:
  daily_goal: "{{unit}} == ml"
  daily_goal_oz: "{{unit}} == fl_oz"
tracker:
  title: Water
  icon: droplet
  color: sky
  value: {kind: quantity, dimension: volume, unit: "{{unit}}"}
  fields:
    drink: {kind: choice, options: [water, tea, juice, milk, other], open: true, label: Drink, only_if: "{{other_drinks}}"}
    caffeine: {kind: quantity, unit: mg, label: Caffeine, only_if: "{{caffeine}}"}
  day: {rollover: "04:00", only_if: "{{late_day}}"}
  metrics:
    day_water: {level: day, formula: "value", label: Water}
    days_met_ml: {formula: "count(day_water >= {{daily_goal}} mL)", label: Days at the goal, only_if: "{{unit}} == ml"}
    days_met_oz: {formula: "count(day_water >= {{daily_goal_oz}} fl_oz_us)", label: Days at the goal, only_if: "{{unit}} == fl_oz"}
  goals:
    daily:
      - {from: "{{created}}", period: day, at_least: "{{daily_goal}}", only_if: "{{unit}} == ml"}
      - {from: "{{created}}", period: day, at_least: "{{daily_goal_oz}}", only_if: "{{unit}} == fl_oz"}
  streak: {enabled: "{{show_streak}}", threshold: "goal:daily", skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: glass, label: Glass, value: "250 mL", only_if: "{{unit}} == ml"}
    - {id: bottle, label: Bottle, value: "500 mL", only_if: "{{unit}} == ml"}
    - {id: tea, label: Tea, value: "250 mL", fields: {drink: tea}, only_if: "{{other_drinks}} and {{unit}} == ml"}
    - {id: glass, label: Glass, value: "8 fl_oz_us", only_if: "{{unit}} == fl_oz"}
    - {id: bottle, label: Bottle, value: "16.9 fl_oz_us", only_if: "{{unit}} == fl_oz"}
    - {id: tea, label: Tea, value: "8 fl_oz_us", fields: {drink: tea}, only_if: "{{other_drinks}} and {{unit}} == fl_oz"}
  view: {chart: bars, period: month, tile: progress}
examples:
  - "- 07:48 500 mL"
  - "- 12:30 250 mL drink=tea caffeine=45"
panels:
  - {chart: ring, period: day, goal: daily, show: [pace], label: Today}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, goal: daily}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, goal: daily, show: [coverage]}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: days_met_ml, show: [coverage], label: Days a week at the goal, only_if: "{{unit}} == ml"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: days_met_oz, show: [coverage], label: Days a week at the goal, only_if: "{{unit}} == fl_oz"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: caffeine, stat: sum, label: Caffeine a day, only_if: "{{caffeine}}"}
---
Tap Glass or Bottle, or write the amount, such as `330 mL`; change the buttons to the containers you use. In mL a Glass is 250 mL and a Bottle 500 mL; in fl oz a Glass is 8 fl oz and a Bottle 16.9 fl oz, written `fl_oz_us`, such as `12 fl_oz_us`. An amount in the other unit is converted, so either can be written. The goal is judged by the day, and the days a week at the goal count each day once; a day with no entry is left out, never counted as zero. When other drinks count, tap Tea or write `drink=` to say what you drank, and it counts toward the goal. When caffeine is counted separately, write it in mg, such as `caffeine=95`; if you also use Caffeine & alcohol, log coffee there instead, so no cup is counted twice. Write down here which drinks count, so every writer counts the same way.
