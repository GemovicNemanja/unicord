---
unicord: 1
type: template
name: period
title: Period
summary: The days of your period and how heavy each was, with your cycle length.
icon: calendarDot
version: 4
pack: body
of: tracker
params:
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: Period
  icon: calendarDot
  color: pink
  sensitivity: sensitive
  value: {kind: scale, min: 1, max: 4, labels: [spotting, light, medium, heavy], label: Flow}
  fields:
    start: {kind: check, default: false, label: First day}
    symptoms: {kind: choice, multiple: true, options: [cramps, headache, bloating, tender, low_mood, tired], open: true, label: Symptoms}
  cardinality: {max: 1, per: day}
  metrics:
    cycle_day: {level: day, formula: "days_since(start) + 1", label: Cycle day}
    cycle_length: {formula: "time_between(start, 6)", label: Usual cycle length}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: started, label: Started today, value: 3, fields: {start: true}}
    - {id: spotting, label: Spotting, value: 1}
    - {id: light, label: Light, value: 2}
    - {id: medium, label: Medium, value: 3}
    - {id: heavy, label: Heavy, value: 4}
  view: {chart: heatmap, period: quarter, tile: value}
examples:
  - "- 3 start=true symptoms=cramps"
  - "- 2"
panels:
  - {chart: heatmap, period: quarter, bucket: day, label: Calendar}
  - {chart: number, period: lifetime, field: cycle_length}
  - {chart: number, period: day, field: cycle_day}
---
One line a day while your period lasts, without a time: tap Started today on the first day, then how heavy each day is. The period ends with the last day you logged. Symptoms are optional. The cycle length is the median of your last cycles; there are no predictions and nothing about fertility. This is a Markdown file in your Unicord folder, and it syncs only where that folder does.
