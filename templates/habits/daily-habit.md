---
unicord: 1
type: template
name: daily-habit
title: Daily habit
summary: Something you want to do every day or a few days a week, such as meditating, reading or writing a journal.
icon: checkSquare
version: 6
pack: habits
of: tracker
params:
  name: {kind: text, max_length: 60, label: Habit}
  schedule: {kind: check, default: false, label: Schedule, help: "Some days a week, chosen weekdays, or every few days. Off: every day."}
  repeats: {kind: choice, options: [days_a_week, weekdays, every_few_days], labels: {days_a_week: Days a week, weekdays: Weekdays, every_few_days: Every few days}, default: days_a_week, label: Repeats}
  days_per_week: {kind: count, min: 1, max: 7, default: 3, label: Days a week}
  weekdays: {kind: list, of: {kind: choice, options: [mon, tue, wed, thu, fri, sat, sun]}, min_items: 1, max_items: 7, default: "mon,wed,fri", label: "On", help: "The days, such as mon, wed, fri."}
  every_days: {kind: count, min: 2, max: 365, default: 2, label: Every, help: "How many days apart, such as 3 for every third day."}
  measure: {kind: check, default: false, label: Minutes or a count, help: Instead of done. Part of the way still counts.}
  measure_kind: {kind: choice, options: [minutes, count], labels: {minutes: Minutes, count: A count}, default: minutes, label: Measure}
  minutes: {kind: duration, default: "10m", label: Minutes a day}
  daily_count: {kind: count, min: 1, default: 10, label: Count a day, help: "Such as pages."}
  skip_pause: {kind: check, default: false, label: Skip and pause, help: "Skip a day, or pause for a holiday, without losing your streak."}
  late_day: {kind: check, default: false, label: "My day starts at 04:00", help: Late nights count for the day before.}
  show_streak: {kind: check, default: true, label: Show a streak, help: "On for habits. Forgiving: skips and pauses don’t break it, and neither does one missed day."}
ask_if:
  repeats: "{{schedule}}"
  days_per_week: "{{repeats}} == days_a_week"
  weekdays: "{{repeats}} == weekdays"
  every_days: "{{repeats}} == every_few_days"
  measure_kind: "{{measure}}"
  minutes: "{{measure_kind}} == minutes"
  daily_count: "{{measure_kind}} == count"
presets:
  meditation:
    title: Meditation
    summary: Minutes you sit each day, with your totals by week, month and year.
    icon: recent
    params: {name: Meditation, measure: true, measure_kind: minutes, minutes: "10m", show_streak: false}
  reading:
    title: Reading
    summary: Pages you read each day, with part of the way still counting.
    icon: file
    params: {name: Reading, measure: true, measure_kind: count, daily_count: 20}
  journal:
    title: Journal
    summary: A day you write in your journal, marked done in one tap.
    icon: pencil
    params: {name: Journal}
tracker:
  title: "{{name}}"
  icon: checkSquare
  color: green
  value: {kind: check}
  fields:
    amount: {kind: count, min: 0, label: How many}
  cardinality: {max: 1, per: day, only_if: "!{{measure}}"}
  day: {rollover: "04:00", only_if: "{{late_day}}"}
  schedule:
    - {from: "{{created}}", count: 7, per: week, only_if: "!{{schedule}}"}
    - {from: "{{created}}", count: "{{days_per_week}}", per: week, only_if: "{{repeats}} == days_a_week"}
    - {from: "{{created}}", weekdays: "{{weekdays}}", only_if: "{{repeats}} == weekdays"}
    - {from: "{{created}}", every_days: "{{every_days}}", only_if: "{{repeats}} == every_few_days"}
  goals:
    weekly:
      - {from: "{{created}}", period: week, measure: days, at_least: 7, only_if: "!{{schedule}}"}
      - {from: "{{created}}", period: week, measure: days, at_least: "{{days_per_week}}", only_if: "{{repeats}} == days_a_week"}
    minutes: [{from: "{{created}}", period: day, field: dur, at_least: "{{minutes}}", partial_credit: true, only_if: "{{measure_kind}} == minutes"}]
    count: [{from: "{{created}}", period: day, field: amount, at_least: "{{daily_count}}", partial_credit: true, only_if: "{{measure_kind}} == count"}]
  streak: {enabled: "{{show_streak}}", skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: done, label: Done, value: done, toggle: true, only_if: "!{{measure}}"}
    - {id: minutes, label: "Done · {{minutes}}", value: done, fields: {dur: "{{minutes}}"}, only_if: "{{measure_kind}} == minutes"}
    - {id: count, label: "Done · {{daily_count}}", value: done, fields: {amount: "{{daily_count}}"}, only_if: "{{measure_kind}} == count"}
    - {id: skip, label: Skip today, value: skipped, only_if: "{{skip_pause}}"}
  view: {chart: heatmap, period: year, tile: streak}
examples:
  - "- 07:10 done"
  - "- 21:30 done dur=15m amount=20"
  - "- skipped // travelling"
panels:
  - {chart: heatmap, period: year, bucket: day}
  - {chart: progress, period: week, goal: weekly, label: This week, only_if: "!{{schedule}}"}
  - {chart: progress, period: week, goal: weekly, label: This week, only_if: "{{repeats}} == days_a_week"}
  - {chart: number, period: week, stat: distinct_days, where: "value == true", label: Days done this week, only_if: "{{repeats}} == weekdays"}
  - {chart: number, period: week, stat: distinct_days, where: "value == true", label: Days done this week, only_if: "{{repeats}} == every_few_days"}
  - {chart: number, period: week, field: dur, stat: sum, label: Minutes this week, only_if: "{{measure_kind}} == minutes"}
  - {chart: number, period: month, field: dur, stat: sum, label: Minutes this month, only_if: "{{measure_kind}} == minutes"}
  - {chart: number, period: year, field: dur, stat: sum, label: Minutes this year, only_if: "{{measure_kind}} == minutes"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: dur, stat: sum, label: Minutes a week, only_if: "{{measure_kind}} == minutes"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, field: amount, stat: sum, goal: count, label: Count a day, only_if: "{{measure_kind}} == count"}
  - {chart: number, period: lifetime, stat: streak, show: [best], only_if: "{{show_streak}}"}
  - {chart: number, period: {rolling: "30d"}, stat: distinct_days, where: "value == true", label: Days done in the last 30}
  - {source: days, period: {rolling: "90d"}, group_by: {expr: "weekday(it.date)"}, columns: [{id: done, field: value, stat: count, label: Days done}], chart: bars, label: Done by weekday}
---
Tap Done on each day you do it, and fill in a day you missed by adding its line. Without a schedule the habit is due every day of the week; with one, it is due only on its days: a number of days a week, the weekdays you chose, or every few days. The goal counts the days done this week against the days a week you set. With minutes or a count, each entry carries them (`dur=15m`, `amount=20`, such as pages), part of the way still counts, and the button logs the day's amount in one tap. With skip and pause, tap Skip today on a day that should not count; to pause for a holiday, add `paused: [[2027-01-02, 2027-01-09]]` to the schedule's version. A skipped or paused day is not due, so it never breaks the streak, and one missed week or day right after a kept one is forgiven.
