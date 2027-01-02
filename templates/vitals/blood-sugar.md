---
unicord: 1
type: template
name: blood-sugar
title: Blood sugar
summary: Each reading from your meter, with when you took it and your own averages.
icon: droplet
version: 1
pack: vitals
of: tracker
params:
  name: {kind: text, max_length: 60, default: Blood sugar, label: Name}
  unit: {kind: choice, options: [mg_dl, mmol_l], writes: {mg_dl: mg/dL, mmol_l: mmol/L}, default: mg_dl, label: Unit}
  carbs: {kind: check, default: false, label: Carbs, help: "Grams with each reading, when it was a meal."}
  insulin: {kind: check, default: false, label: Insulin, help: "Units taken, and which kind if you like."}
  activity: {kind: check, default: false, label: Activity, help: "A word on what you did, such as a walk."}
  note: {kind: check, default: false, label: A note, help: Anything else about the reading.}
  my_range: {kind: check, default: false, label: My range, help: "Numbers you choose; none are suggested. Adds the share of readings inside them."}
  range_low: {kind: quantity, dimension: dimensionless, min: 0, required: false, label: From}
  range_high: {kind: quantity, dimension: dimensionless, min: 0, required: false, label: To}
  show_streak: {kind: check, default: false, label: Show a streak, help: Days in a row with a reading.}
ask_if:
  range_low: "{{my_range}}"
  range_high: "{{my_range}}"
tracker:
  title: "{{name}}"
  icon: droplet
  color: cyan
  sensitivity: sensitive
  value: {kind: quantity, unit: "{{unit}}", min: 0, label: Reading, display: {precision: 1, only_if: "{{unit}} == mmol_l"}}
  fields:
    when: {kind: choice, options: [fasting, before_meal, after_meal, bedtime, other], label: When}
    carbs: {kind: quantity, unit: g, min: 0, label: Carbs, only_if: "{{carbs}}"}
    insulin: {kind: quantity, dimension: dimensionless, min: 0, label: Insulin units, only_if: "{{insulin}}"}
    insulin_kind: {kind: choice, options: [rapid, long], open: true, label: Kind of insulin, only_if: "{{insulin}}"}
    activity: {kind: choice, options: [walk], open: true, label: Activity, only_if: "{{activity}}"}
    note: {kind: text, max_length: 200, label: Note, only_if: "{{note}}"}
  polarity: neutral
  aggregate:
    value: {day: mean, period: mean, weight: entry}
  goals:
    range:
      - {from: "{{created}}", period: day, between: ["{{range_low}}", "{{range_high}}"], only_if: "{{my_range}} and {{range_low}} and {{range_high}}"}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  quick_log: [value, when]
  view: {chart: line, period: month}
examples:
  - "- 07:10 96 when=fasting"
  - '- 13:05 132 when=after_meal carbs=60 insulin=4 insulin_kind=rapid activity=walk note="pasta at lunch"'
  - "- 22:15 110 when=bedtime"
panels:
  - {chart: number, period: {rolling: "7d"}, show: [coverage], label: "7-day average"}
  - {chart: line, period: {rolling: "7d"}, bucket: day, show: [coverage], label: A week of readings, only_if: "!{{my_range}} or !{{range_low}} or !{{range_high}}"}
  - {chart: line, period: {rolling: "7d"}, bucket: day, goal: range, show: [coverage], label: A week of readings, only_if: "{{my_range}} and {{range_low}} and {{range_high}}"}
  - {source: entries, period: {rolling: "30d"}, group_by: when, columns: [{id: average, field: value, stat: mean, label: Average}, {id: readings, field: value, stat: count, label: Readings}], chart: table, label: Average by when}
  - {source: entries, period: {rolling: "14d"}, group_by: {expr: "if(value < {{range_low}}, 'below', if(value > {{range_high}}, 'above', 'in range'))"}, columns: [{id: readings, field: value, stat: count, label: Readings}], chart: bars, label: In your range, only_if: "{{my_range}} and {{range_low}} and {{range_high}}"}
---
One line for each reading from your meter: its number in the unit set here, with no unit after it, and when you took it, such as `when=after_meal`. When you took it is fasting, before a meal, after a meal, bedtime or other. Every reading is kept: a day counts the mean of its readings, an average over several days is the mean of every reading in them, and a day without a reading stays empty, never zero. With My range on, the numbers you chose are drawn on the chart, and the readings inside, above and below them are counted; nothing here calls a reading high, low, good or bad, and no number is suggested. Carbs in grams, insulin units with their kind, a word on what you did and a note are optional, each once you turn it on.
