---
unicord: 1
type: template
name: a-reading-each-day
title: A reading each day
summary: One number a day you measure yourself, such as resting heart rate, with a smooth trend.
icon: trendUp
version: 1
pack: vitals
of: tracker
params:
  name: {kind: text, max_length: 60, label: Name}
  unit: {kind: text, max_length: 20, label: Unit, help: "Such as bpm, % or ms."}
  day_counts: {kind: choice, options: [first, last, max, sum], labels: {first: First of the day, last: Last, max: Highest, sum: Total}, default: first, label: How a day counts}
  goal: {kind: quantity, dimension: dimensionless, required: false, label: Goal, help: "Optional. With no goal it shows the number and its trend; at most, at least or near a number when you set one."}
  direction: {kind: choice, options: [at_most, at_least, near], labels: {at_most: at most, at_least: at least, near: near}, default: near, label: Toward it}
  band: {kind: quantity, dimension: dimensionless, min: 0, default: 1, label: Within, help: "How far either side of it still counts, in your unit."}
  note: {kind: check, default: false, label: A note, help: "A few words with a reading, such as how you slept or where you measured."}
  show_streak: {kind: check, default: false, label: Show a streak, help: Days in a row with a reading.}
ask_if:
  band: "{{goal}} and {{direction}} == near"
presets:
  resting-heart-rate:
    title: Resting heart rate
    summary: Your heart rate at rest, in beats a minute, best taken before you get up.
    params: {name: Resting heart rate, unit: bpm}
  body-temperature:
    title: Body temperature
    summary: Your temperature in degrees Celsius, or Fahrenheit if you change the unit to degF.
    params: {name: Body temperature, unit: degC}
  blood-oxygen:
    title: Blood oxygen
    summary: The oxygen reading from a finger clip or a watch, in %.
    params: {name: Blood oxygen, unit: "%"}
  hrv:
    title: HRV
    summary: Heart rate variability from your watch or chest strap, in ms.
    params: {name: HRV, unit: ms}
tracker:
  title: "{{name}}"
  icon: trendUp
  color: blue
  value: {kind: quantity, unit: "{{unit}}"}
  fields:
    note: {kind: text, max_length: 200, label: Note, only_if: "{{note}}"}
  polarity: neutral
  aggregate: "{{day_counts}}"
  goals:
    target:
      - {from: "{{created}}", period: day, at_most: "{{goal}}", only_if: "{{goal}} and {{direction}} == at_most"}
      - {from: "{{created}}", period: day, at_least: "{{goal}}", only_if: "{{goal}} and {{direction}} == at_least"}
      - {from: "{{created}}", period: day, between: ["= {{goal}} - {{band}}", "= {{goal}} + {{band}}"], only_if: "{{goal}} and {{direction}} == near"}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  view: {chart: line, period: month, trend: "sma:7"}
examples:
  - "- 07:05 58"
  - '- 21:30 61 note="after a walk"'
  - "- 07:10 57"
panels:
  - {chart: number, period: day, label: Today}
  - {chart: line, period: {rolling: "30d"}, bucket: day, trend: "sma:7", show: [coverage], only_if: "!{{goal}}"}
  - {chart: line, period: {rolling: "30d"}, bucket: day, trend: "sma:7", goal: target, show: [coverage], only_if: "{{goal}}"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, stat: mean, show: [coverage], label: "7-day means", only_if: "{{day_counts}} != sum"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, show: [coverage], label: Total a week, only_if: "{{day_counts}} == sum"}
---
One number you measure yourself, logged whenever you take it, such as `58`; it is in the unit set here, so leave the unit off. Every reading is kept, and a day counts by its first reading, its last, its highest or their total, as set here. The trend is the mean of the days logged among the last 7, and a day without a reading stays empty: it is never a zero. A goal is optional: at most, at least or near a number, within a range either side, and a day counts by the value it takes. No preset says what a normal number is. With a note on, add a few words to a reading, such as `note="after a walk"`.
