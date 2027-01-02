---
unicord: 1
type: template
name: medication
title: Medication
summary: Each dose marked taken in one tap, at the times you take it if you set them.
icon: pill
version: 5
pack: health
of: tracker
params:
  medicine: {kind: text, max_length: 60, label: Medicine}
  on_schedule: {kind: check, default: false, label: On a schedule, help: "Each time becomes its own row under Today, due until an hour after."}
  times: {kind: list, of: {kind: time}, min_items: 1, max_items: 4, default: "08:00,20:00", label: Times, help: "Such as 08:00, 20:00."}
  days: {kind: choice, options: [every_day, weekdays], labels: {every_day: Every day, weekdays: Some days}, default: every_day, label: Days}
  weekdays: {kind: list, of: {kind: choice, options: [mon, tue, wed, thu, fri, sat, sun]}, min_items: 1, max_items: 7, default: "mon,wed,fri", label: "On", help: "The days, such as mon, wed, fri."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
ask_if:
  times: "{{on_schedule}}"
  days: "{{on_schedule}}"
  weekdays: "{{days}} == weekdays"
  show_streak: "!{{on_schedule}}"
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
  schedule:
    - {from: "{{created}}", daily: true, at: "{{times}}", window_minutes: 60, only_if: "{{days}} == every_day"}
    - {from: "{{created}}", weekdays: "{{weekdays}}", at: "{{times}}", window_minutes: 60, only_if: "{{days}} == weekdays"}
  metrics:
    since_last: {level: now, formula: "since(value == true)", label: Since the last dose}
    times_taken: {level: day, formula: "case(slot_state(@self, today(), 1), 'onTime', 1, 'early', 1, 'late', 1, 0) + case(slot_state(@self, today(), 2), 'onTime', 1, 'early', 1, 'late', 1, 0) + case(slot_state(@self, today(), 3), 'onTime', 1, 'early', 1, 'late', 1, 0) + case(slot_state(@self, today(), 4), 'onTime', 1, 'early', 1, 'late', 1, 0)", label: Times taken, only_if: "{{on_schedule}}"}
    times_due: {level: day, formula: "case(slot_state(@self, today(), 1), null, 0, 'upcoming', 0, 1) + case(slot_state(@self, today(), 2), null, 0, 'upcoming', 0, 1) + case(slot_state(@self, today(), 3), null, 0, 'upcoming', 0, 1) + case(slot_state(@self, today(), 4), null, 0, 'upcoming', 0, 1)", label: Times due, only_if: "{{on_schedule}}"}
    taken_of_due: {level: period, formula: "100 % * sum(times_taken) / sum(times_due)", precision: 0, label: Taken of the times due, only_if: "{{on_schedule}}"}
  streak: {enabled: "{{show_streak}}", skip: pause, excused: pause, never_miss_twice: true}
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
  - {chart: number, period: {rolling: "28d"}, stat: distinct_days, where: "value == true", label: Days taken in the last 28, only_if: "!{{on_schedule}}"}
  - {chart: number, period: {rolling: "28d"}, field: taken_of_due, label: Taken of the times due in the last 28 days, only_if: "{{on_schedule}}"}
  - {chart: number, period: day, field: since_last}
---
Tap Taken when you take it, at the time you take it; tap it again for each dose of a day. Tap Skipped when you leave one out, with a note saying why if you like. The dose and side effects are optional. Use the template once for each medicine.

On a schedule, each time is its own row under Today. A dose taken within an hour either side of a time is on time; one taken outside every window counts as early or late at the nearest time still open, and one more inside a window already taken is extra. A time is due until its hour is up, then overdue until the day ends, then missed. Taken of the times due counts only the times that were due: a time not taken yet whose hour isn’t up is left out, and so is a day the schedule doesn’t name. It sends no reminders; add one when you want it.
