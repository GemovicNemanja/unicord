---
unicord: 1
type: template
name: caffeine-and-alcohol
title: Caffeine & alcohol
summary: Each coffee, tea or drink in one tap, against daily limits.
icon: cup
version: 5
pack: health
of: tracker
params:
  track: {kind: choice, options: [caffeine, alcohol, both], labels: {caffeine: Caffeine, alcohol: Alcohol, both: Both}, default: both, label: Track}
  caffeine_limit: {kind: quantity, unit: mg, min: 0, default: 400, label: Most caffeine}
  alcohol_limit: {kind: count, min: 0, default: 2, label: Most drinks}
  unit_size: {kind: check, default: false, label: Unit size, help: "A UK unit (8 g), a US drink (14 g), or your own."}
  drink_grams: {kind: quantity, unit: g, min: 1, max: 100, default: 10, label: One drink is, help: "Grams of alcohol: 8 for a UK unit, 14 for a US drink."}
  free_days_goal: {kind: check, default: false, label: Alcohol-free days, help: How many a week you want.}
  free_days: {kind: count, min: 1, max: 7, default: 2, label: Days a week}
  cutoff: {kind: check, default: false, label: Caffeine cutoff, help: "A time after which caffeine shows as late, like 14:00."}
  cutoff_time: {kind: time, default: "14:00", label: Late after}
  weekly_limit: {kind: check, default: false, label: Weekly alcohol limit, help: "Instead of the daily one, or as well."}
  weekly_drinks: {kind: count, min: 0, default: 7, label: Most drinks a week}
  money: {kind: check, default: false, label: Money spent, help: Add a price to each drink.}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
ask_if:
  caffeine_limit: "{{track}} != alcohol"
  alcohol_limit: "{{track}} != caffeine"
  unit_size: "{{track}} != caffeine"
  drink_grams: "{{unit_size}}"
  free_days_goal: "{{track}} != caffeine"
  free_days: "{{free_days_goal}}"
  cutoff: "{{track}} != alcohol"
  cutoff_time: "{{cutoff}}"
  weekly_limit: "{{track}} != caffeine"
  weekly_drinks: "{{weekly_limit}}"
tracker:
  title: Caffeine & alcohol
  icon: cup
  color: teal
  fields:
    drink: {kind: choice, options: [espresso, coffee, tea, energy_drink, beer, wine, spirit, other], open: true, label: Drink}
    caffeine: {kind: quantity, unit: mg, label: Caffeine, only_if: "{{track}} != alcohol"}
    alcohol: {kind: quantity, dimension: dimensionless, label: Alcohol (standard drinks), help: "One drink is {{drink_grams}} g of alcohol.", only_if: "{{track}} != caffeine"}
    cost: {kind: quantity, dimension: currency, label: Cost, only_if: "{{money}}"}
  polarity: limit
  metrics:
    last_caffeine: {level: day, formula: "if(caffeine > 0 mg, clock(last_entry(@self, caffeine > 0 mg)), null)", label: Last caffeine, only_if: "{{track}} != alcohol"}
  goals:
    caffeine: [{from: "{{created}}", period: day, field: caffeine, at_most: "{{caffeine_limit}}", only_if: "{{track}} != alcohol"}]
    alcohol: [{from: "{{created}}", period: day, field: alcohol, at_most: "{{alcohol_limit}}", only_if: "{{track}} != caffeine"}]
    alcohol-free: [{from: "{{created}}", period: week, measure: days, days_meeting: "= coalesce(alcohol, 0) == 0", at_least: "{{free_days}}", only_if: "{{free_days_goal}}"}]
    alcohol-week: [{from: "{{created}}", period: week, field: alcohol, at_most: "{{weekly_drinks}}", only_if: "{{weekly_limit}}"}]
  rules:
    - {id: late-caffeine, "on": entry, when: "coalesce(caffeine, 0 mg) > 0 mg and clock(entry.when) >= clock('{{cutoff_time}}')", then: warn, say: After your caffeine cutoff, only_if: "{{cutoff}}"}
  streak: {enabled: "{{show_streak}}", threshold: "goal:alcohol", skip: pause, excused: pause, never_miss_twice: true, only_if: "{{track}} != caffeine"}
  actions:
    - {id: espresso, label: Espresso, fields: {drink: espresso, caffeine: "63 mg"}, only_if: "{{track}} != alcohol"}
    - {id: coffee, label: Coffee, fields: {drink: coffee, caffeine: "95 mg"}, only_if: "{{track}} != alcohol"}
    - {id: tea, label: Tea, fields: {drink: tea, caffeine: "47 mg"}, only_if: "{{track}} != alcohol"}
    - {id: energy-drink, label: Energy drink, fields: {drink: energy_drink, caffeine: "80 mg"}, only_if: "{{track}} != alcohol"}
    - {id: beer, label: Beer, fields: {drink: beer, alcohol: 1}, only_if: "{{track}} != caffeine"}
    - {id: wine, label: Wine, fields: {drink: wine, alcohol: 1}, only_if: "{{track}} != caffeine"}
    - {id: spirit, label: Spirit, fields: {drink: spirit, alcohol: 1}, only_if: "{{track}} != caffeine"}
  view: {chart: bars, period: week, tile: remaining}
examples:
  - "- 08:10 drink=coffee caffeine=95"
  - "- 20:30 drink=wine alcohol=1"
panels:
  - {chart: progress, period: day, field: caffeine, goal: caffeine, show: [remaining], label: Caffeine today, only_if: "{{track}} != alcohol"}
  - {chart: progress, period: day, field: alcohol, goal: alcohol, show: [remaining], label: Alcohol today, only_if: "{{track}} != caffeine"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: caffeine, goal: caffeine, only_if: "{{track}} != alcohol"}
  - {chart: number, period: day, field: last_caffeine, only_if: "{{track}} != alcohol"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: alcohol, goal: alcohol, only_if: "{{track}} != caffeine"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: alcohol, stat: sum, label: Alcohol a week, only_if: "{{track}} != caffeine"}
  - {chart: progress, period: week, field: alcohol, goal: alcohol-week, show: [remaining], label: Alcohol this week, only_if: "{{weekly_limit}}"}
  - {chart: number, period: week, goal: alcohol-free, label: Alcohol-free days this week, only_if: "{{free_days_goal}}"}
---
Tap a drink: each button writes its usual caffeine in mg or its alcohol in standard drinks, and you can change the buttons to your own drinks and amounts. A standard drink is whatever size you decide here, such as a UK unit (8 g of alcohol) or a US drink (14 g); write it down so every writer counts the same way. A large glass of wine can be `alcohol=1.5`, and with money spent on, a drink's price goes in `cost=`. Choosing caffeine or alcohol alone leaves the other out; a streak counts days within the alcohol limit. In More options you can say how big one drink is, aim for alcohol-free days each week, add a weekly limit, and mark caffeine after a time of day as late.
