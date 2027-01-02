---
unicord: 1
type: template
name: daily-habit
title: Daily habit
summary: Something you want to do, ticked off on the days it’s due, with a forgiving streak.
icon: checkSquare
version: 7
pack: habits
of: tracker
params:
  name: {kind: text, max_length: 60, label: Name}
  repeats: {kind: choice, options: [every_day, days_a_week, weekdays, every_few_days, days_a_month], labels: {every_day: Every day, days_a_week: Days a week, weekdays: Weekdays, every_few_days: Every few days, days_a_month: Days a month}, default: every_day, label: Repeats, help: "Or some days a week, weekdays, every few days, or days a month."}
  days_per_week: {kind: count, min: 1, max: 7, default: 3, label: Days a week}
  weekdays: {kind: list, of: {kind: choice, options: [mon, tue, wed, thu, fri, sat, sun]}, min_items: 1, max_items: 7, default: "mon,wed,fri", label: "On", help: "The days, such as mon, wed, fri."}
  every_days: {kind: count, min: 2, max: 365, default: 2, label: Every, help: "How many days apart, such as 3 for every third day."}
  days_per_month: {kind: count, min: 1, max: 28, default: 10, label: Days a month}
  counts: {kind: choice, options: [done, times_a_day, minutes, count], labels: {done: Done, times_a_day: Times a day, minutes: Minutes, count: A count}, default: done, label: What counts}
  times_a_day: {kind: count, min: 2, max: 12, default: 3, label: Times a day}
  minutes: {kind: duration, default: "10m", label: Minutes a day}
  daily_count: {kind: count, min: 1, default: 10, label: Count a day, help: "Such as pages."}
  time_of_day: {kind: check, default: false, label: Time of day, help: Groups it under Today with others due then.}
  part_of_day: {kind: choice, options: [morning, afternoon, evening, anytime], writes: {morning: Morning, afternoon: Afternoon, evening: Evening, anytime: Anytime}, default: morning, label: Part of the day}
  detail: {kind: check, default: false, label: Add a detail to each entry, help: "A note, a 1 to 5 rating, or a word you pick from a list."}
  detail_kind: {kind: choice, options: [note, rating, word], labels: {note: A note, rating: "A rating, 1 to 5", word: A word from a list}, default: note, label: Detail}
  detail_words: {kind: list, of: {kind: choice, open: true}, default: "easy,okay,hard", label: Words, help: "The ones you pick from, separated by commas. You can type any other."}
  skip_pause: {kind: check, default: false, label: Skip and pause, help: "Skip one day, or pause for a holiday or illness. Neither counts against you."}
  days_off: {kind: check, default: false, label: Days off, help: A missed due day uses one up and keeps the streak going.}
  days_off_count: {kind: count, min: 1, max: 10, default: 2, label: Days off a month}
  late_day: {kind: check, default: false, label: "My day starts at 04:00", help: Ticking it after midnight counts for the day before.}
  show_streak: {kind: check, default: true, label: Show a streak, help: "Due days in a row you did it. Forgiving: skips, pauses and days off don’t break it."}
ask_if:
  days_per_week: "{{repeats}} == days_a_week"
  weekdays: "{{repeats}} == weekdays"
  every_days: "{{repeats}} == every_few_days"
  days_per_month: "{{repeats}} == days_a_month"
  times_a_day: "{{counts}} == times_a_day"
  minutes: "{{counts}} == minutes"
  daily_count: "{{counts}} == count"
  part_of_day: "{{time_of_day}}"
  detail_kind: "{{detail}}"
  detail_words: "{{detail_kind}} == word"
  days_off_count: "{{days_off}}"
presets:
  meditation:
    title: Meditation
    summary: Minutes you sit each day, with your totals by week, month and year.
    icon: recent
    params: {name: Meditation, counts: minutes, minutes: "10m", show_streak: false}
  reading:
    title: Reading
    summary: Pages you read each day, with part of the way still counting.
    icon: file
    params: {name: Reading, counts: count, daily_count: 20}
  journal:
    title: Journal
    summary: A day you write in your journal, marked done in one tap.
    icon: pencil
    params: {name: Journal}
  language-practice:
    title: Language practice
    summary: Minutes of practice each day, with part of the way still counting.
    icon: recent
    params: {name: Language practice, counts: minutes, minutes: "15m"}
  practise-an-instrument:
    title: Practise an instrument
    summary: Minutes you play, five days a week, with your totals by week and month.
    icon: play
    params: {name: Instrument practice, repeats: days_a_week, days_per_week: 5, counts: minutes, minutes: "20m"}
  study:
    title: Study
    summary: Minutes you study on weekdays, with your totals by week and month.
    icon: list
    params: {name: Study, repeats: weekdays, weekdays: "mon,tue,wed,thu,fri", counts: minutes, minutes: "30m"}
  stretch:
    title: Stretch
    summary: A day you stretch, ticked off in the morning in one tap.
    icon: heart
    params: {name: Stretch, time_of_day: true, part_of_day: morning}
  brush-and-floss:
    title: Brush and floss
    summary: Twice a day, morning and evening, with 1 of 2 shown as you go.
    icon: droplet
    params: {name: Brush and floss, counts: times_a_day, times_a_day: 2}
  walk-the-dog:
    title: Walk the dog
    summary: Each walk ticked off, three times a day, with 2 of 3 shown as you go.
    icon: arrowRight
    params: {name: Walk the dog, counts: times_a_day, times_a_day: 3}
  tidy-up:
    title: Tidy up
    summary: A tidy in the evening, ticked off in one tap.
    icon: archive
    params: {name: Tidy up, time_of_day: true, part_of_day: evening}
  gratitude:
    title: Gratitude
    summary: One thing you’re grateful for each day, written in a line.
    icon: smile
    params: {name: Gratitude, detail: true, detail_kind: note}
  weekly-review:
    title: Weekly review
    summary: Once a week, on any day, with a note on how the week went.
    icon: calendarDot
    params: {name: Weekly review, repeats: days_a_week, days_per_week: 1, detail: true, detail_kind: note}
  therapy-homework:
    title: Therapy homework
    summary: The practice you agreed on, a few days a week, with how it went from 1 to 5.
    icon: circleCheck
    params: {name: Therapy homework, repeats: days_a_week, days_per_week: 3, detail: true, detail_kind: rating}
tracker:
  title: "{{name}}"
  icon: checkSquare
  color: green
  group: "{{part_of_day}}"
  value: {kind: check}
  fields:
    amount: {kind: count, min: 0, label: How many}
    note: {kind: text, max_length: 200, label: Note, only_if: "{{detail_kind}} == note"}
    rating: {kind: scale, min: 1, max: 5, label: Rating, only_if: "{{detail_kind}} == rating"}
    word: {kind: choice, options: "{{detail_words}}", open: true, label: Word, only_if: "{{detail_kind}} == word"}
  cardinality: {max: 1, per: day, only_if: "{{counts}} == done"}
  day: {rollover: "04:00", only_if: "{{late_day}}"}
  schedule:
    - {from: "{{created}}", daily: true, only_if: "{{repeats}} == every_day"}
    - {from: "{{created}}", count: "{{days_per_week}}", per: week, only_if: "{{repeats}} == days_a_week"}
    - {from: "{{created}}", weekdays: "{{weekdays}}", only_if: "{{repeats}} == weekdays"}
    - {from: "{{created}}", every_days: "{{every_days}}", only_if: "{{repeats}} == every_few_days"}
    - {from: "{{created}}", count: "{{days_per_month}}", per: month, only_if: "{{repeats}} == days_a_month"}
  goals:
    weekly:
      - {from: "{{created}}", period: week, measure: days, at_least: 7, only_if: "{{repeats}} == every_day"}
      - {from: "{{created}}", period: week, measure: days, at_least: "{{days_per_week}}", only_if: "{{repeats}} == days_a_week"}
    monthly: [{from: "{{created}}", period: month, measure: days, at_least: "{{days_per_month}}", only_if: "{{repeats}} == days_a_month"}]
    times: [{from: "{{created}}", period: day, measure: entries, at_least: "{{times_a_day}}", partial_credit: true, only_if: "{{counts}} == times_a_day"}]
    minutes: [{from: "{{created}}", period: day, field: dur, at_least: "{{minutes}}", partial_credit: true, only_if: "{{counts}} == minutes"}]
    count: [{from: "{{created}}", period: day, field: amount, at_least: "{{daily_count}}", partial_credit: true, only_if: "{{counts}} == count"}]
  streak: {enabled: "{{show_streak}}", skip: pause, excused: pause, never_miss_twice: true, freezes: {count: "{{days_off_count}}", per: month, only_if: "{{days_off}}"}}
  actions:
    - {id: done, label: Done, value: done, toggle: true, only_if: "{{counts}} == done"}
    - {id: partly, label: Partly, value: partial, only_if: "{{counts}} == done"}
    - {id: once, label: Done once, value: done, only_if: "{{counts}} == times_a_day"}
    - {id: minutes, label: "Done · {{minutes}}", value: done, fields: {dur: "{{minutes}}"}, only_if: "{{counts}} == minutes"}
    - {id: count, label: "Done · {{daily_count}}", value: done, fields: {amount: "{{daily_count}}"}, only_if: "{{counts}} == count"}
    - {id: skip, label: Skip today, value: skipped, only_if: "{{skip_pause}}"}
  view: {chart: heatmap, period: year, tile: streak}
examples:
  - "- 07:10 done"
  - "- 21:30 done dur=15m amount=20"
  - "- skipped // travelling"
  - "- 18:40 partial"
  - "- 20:15 done rating=4"
panels:
  - {chart: strip, period: week, bucket: day, goal: weekly, label: This week, only_if: "{{repeats}} == every_day or {{repeats}} == days_a_week"}
  - {chart: strip, period: week, bucket: day, label: This week, only_if: "{{repeats}} == weekdays or {{repeats}} == every_few_days or {{repeats}} == days_a_month"}
  - {chart: progress, period: month, goal: monthly, label: This month, only_if: "{{repeats}} == days_a_month"}
  - {chart: progress, period: day, goal: times, label: Today, only_if: "{{counts}} == times_a_day"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, stat: count, goal: times, label: Times a day, only_if: "{{counts}} == times_a_day"}
  - {chart: number, period: week, field: dur, stat: sum, label: Minutes this week, only_if: "{{counts}} == minutes"}
  - {chart: number, period: month, field: dur, stat: sum, label: Minutes this month, only_if: "{{counts}} == minutes"}
  - {chart: number, period: year, field: dur, stat: sum, label: Minutes this year, only_if: "{{counts}} == minutes"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: dur, stat: sum, label: Minutes a week, only_if: "{{counts}} == minutes"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, field: amount, stat: sum, goal: count, label: Count a day, only_if: "{{counts}} == count"}
  - {chart: number, period: lifetime, stat: streak, show: [best], only_if: "{{show_streak}}"}
  - {chart: heatmap, period: {rolling: "119d"}, bucket: day, label: Last 17 weeks}
  - {chart: number, period: {rolling: "30d"}, stat: distinct_days, where: "value == true", label: Days done in the last 30}
  - {source: days, period: {rolling: "84d"}, group_by: {expr: "weekday(it.date)"}, columns: [{id: done, field: value, stat: count, label: Days done}], chart: bars, label: Done by weekday}
---
Tap Done on each day you do it, or Partly on a day you did some of it, and fill in a day you missed by adding its line. It repeats every day, or only on its days: a number of days a week, the weekdays you chose, every few days, or a number of days a month. A due day you don't log stays open, not failed, and the goal counts the days done this week or this month against the days you set. With times a day, tap Done once each time, and the day shows how many so far, such as 2 of 3. With minutes or a count, each entry carries them (`dur=15m`, `amount=20`, such as pages), part of the way still counts, and the button logs the day's amount in one tap. With time of day, it sits under Today with the others due then. With a detail, each entry can carry a note (`note="after lunch"`), a rating from 1 to 5 (`rating=4`) or a word from your list (`word=easy`). With skip and pause, tap Skip today on a day that should not count; to pause for a holiday, add `paused: [[2027-01-02, 2027-01-09]]` to the schedule's version. A skipped or paused day is not due, so it never breaks the streak; one missed day right after a kept one is forgiven, and with days off each further miss uses one of the month's days off instead of ending the run.
