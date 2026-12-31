---
unicord: 1
type: template
name: medication
title: Medication
summary: One medicine, marked taken in one tap, with how many days you took it.
icon: pill
version: 4
pack: health
of: tracker
params:
  medicine: {kind: text, max_length: 60, label: Medicine}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: "{{medicine}}"
  icon: pill
  color: pink
  sensitivity: sensitive
  value: {kind: check, labels: {done: taken, failed: missed}}
  fields:
    dose: {kind: quantity, dimension: [mass, volume, count], label: Dose}
    side_effects: {kind: text, label: Side effects}
  units:
    tablet: {dimension: count, label: tablet}
  metrics:
    since_last: {level: now, formula: "since(value == true)", label: Since the last dose}
  streak: {enabled: "{{show_streak}}", threshold: "= value == true", skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: taken, label: Taken, value: done}
    - {id: skipped, label: Skipped, value: skipped}
  view: {chart: heatmap, period: quarter, tile: strip}
examples:
  - "- 08:05 done"
  - '- 21:10 done dose="1 tablet"'
  - "- skipped // ran out"
panels:
  - {chart: strip, period: week, bucket: day, label: This week}
  - {chart: heatmap, period: quarter, bucket: day}
  - {chart: number, period: {rolling: "28d"}, stat: distinct_days, where: "value == true", label: Days taken in the last 28}
  - {chart: number, period: day, field: since_last}
---
Tap Taken when you take it, at the time you take it; tap it again for each dose of a day. Tap Skipped when you leave one out, with a note saying why if you like. The dose and side effects are optional. Use the template once for each medicine. It has no schedule and sends no reminders; add one when you want it.
