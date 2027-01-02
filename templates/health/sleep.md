---
unicord: 1
type: template
name: sleep
title: Sleep
summary: When you went to bed and woke up, and how rested you feel, against a nightly goal.
icon: crescent
version: 6
pack: health
of: tracker
params:
  name: {kind: text, max_length: 60, default: Sleep, label: Name}
  nightly_goal: {kind: duration, default: "8h", label: Goal}
  diary: {kind: check, default: false, label: Sleep diary details, help: "Time to fall asleep, times woken, time awake in the night and before getting up."}
  factors: {kind: check, default: false, label: What might affect your sleep, help: "Tick coffee, alcohol, a late meal, screens, stress, exercise, pain, illness or travel; add your own."}
  bedtime_goal: {kind: check, default: false, label: Bedtime goal, help: "In bed by a time you pick. Counts the nights you made it this week."}
  bed_by: {kind: time, default: "23:00", label: In bed by}
  up_by: {kind: time, required: false, label: Up by, help: "Leave it empty for no wake time goal."}
  naps: {kind: check, default: false, label: Log naps too, help: "Naps as their own entries, kept out of the nightly total."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it."}
ask_if:
  bed_by: "{{bedtime_goal}}"
  up_by: "{{bedtime_goal}}"
presets:
  sleep-diary:
    title: Sleep diary (CBT-I)
    summary: The diary details each night, with a time to be in bed by and a time to be up by.
    icon: pencil
    params: {diary: true, bedtime_goal: true, up_by: "07:00"}
tracker:
  title: "{{name}}"
  icon: crescent
  color: indigo
  timing: session
  day: {attribute_to: end}
  primary: dur
  fields:
    rested: {kind: scale, min: 1, max: 5, labels: [exhausted, tired, okay, rested, great], label: How rested}
    to_sleep: {kind: duration, label: Time to fall asleep, only_if: "{{diary}}"}
    woke: {kind: count, min: 0, label: Times woken, only_if: "{{diary}}"}
    awake: {kind: duration, label: Time awake in the night, only_if: "{{diary}}"}
    early: {kind: duration, label: Awake before getting up, only_if: "{{diary}}"}
    factors: {kind: choice, multiple: true, options: [coffee, alcohol, late_meal, screens, stress, exercise, pain, illness, travel], open: true, label: What might have affected it, only_if: "{{factors}}"}
    nap: {kind: check, default: false, label: Nap, only_if: "{{naps}}"}
  computed:
    bedtime: {formula: "clock(entry.start)", label: Bedtime}
    wake: {formula: "clock(entry.end)", label: Woke at}
    asleep: {formula: "entry.dur - coalesce(to_sleep, 0 min) - coalesce(awake, 0 min) - coalesce(early, 0 min)", label: Time asleep, only_if: "{{diary}}"}
    efficiency: {formula: "asleep / entry.dur", unit: "%", label: Sleep efficiency, only_if: "{{diary}}"}
    in_bed_by: {formula: "mod(hour(bedtime) * 60 + minute(bedtime) - 1080, 1440) <= mod(hour(clock('{{bed_by}}')) * 60 + minute(clock('{{bed_by}}')) - 1080, 1440)", label: "In bed by {{bed_by}}", only_if: "{{bedtime_goal}}"}
    up_by: {formula: "mod(hour(wake) * 60 + minute(wake) - 1080, 1440) <= mod(hour(clock('{{up_by}}')) * 60 + minute(clock('{{up_by}}')) - 1080, 1440)", label: "Up by {{up_by}}", only_if: "{{up_by}}"}
  metrics:
    night_in_bed_by: {level: day, formula: "if(count(bedtime) > 0, count(in_bed_by), null)", label: "In bed by {{bed_by}}", only_if: "{{bedtime_goal}}"}
    night_up_by: {level: day, formula: "if(count(wake) > 0, count(up_by), null)", label: "Up by {{up_by}}", only_if: "{{up_by}}"}
    nights_in_bed_by: {formula: "count(night_in_bed_by >= 1)", label: "Nights in bed by {{bed_by}}", only_if: "{{bedtime_goal}}"}
    nights_up_by: {formula: "count(night_up_by >= 1)", label: "Nights up by {{up_by}}", only_if: "{{up_by}}"}
  goals:
    nightly:
      - {from: "{{created}}", period: day, field: dur, at_least: "{{nightly_goal}}", only_if: "!{{naps}}"}
      - {from: "{{created}}", period: day, field: dur, where: "not nap", at_least: "{{nightly_goal}}", only_if: "{{naps}}"}
    bedtime: [{from: "{{created}}", period: day, field: night_in_bed_by, at_least: 1, only_if: "{{bedtime_goal}}"}]
    wake-time: [{from: "{{created}}", period: day, field: night_up_by, at_least: 1, only_if: "{{up_by}}"}]
  streak: {enabled: "{{show_streak}}", threshold: "goal:nightly", skip: pause, excused: pause, never_miss_twice: true}
  quick_log: [rested]
  view: {chart: bars, period: week, tile: value, trend: "sma:7"}
examples:
  - "- 23:40..07:05 rested=4"
  - "- 00:15..06:30 rested=2 // late coffee"
  - "- 23:50..06:55 rested=3 to_sleep=30m woke=2 awake=20m early=10m factors=coffee,screens"
  - "- 14:10..14:40 nap=true"
panels:
  - {chart: number, period: day, label: Last night, only_if: "!{{naps}}"}
  - {chart: number, period: day, where: "not nap", label: Last night, only_if: "{{naps}}"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, goal: nightly, only_if: "!{{naps}}"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, where: "not nap", goal: nightly, only_if: "{{naps}}"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, goal: nightly, show: [coverage], only_if: "!{{naps}}"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, where: "not nap", goal: nightly, show: [coverage], only_if: "{{naps}}"}
  - {chart: line, period: {rolling: "30d"}, bucket: day, field: rested, trend: "sma:7", label: Morning rating}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: nights_in_bed_by, show: [coverage], label: Nights a week in bed on time, only_if: "{{bedtime_goal}}"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: nights_up_by, show: [coverage], label: Nights a week up on time, only_if: "{{up_by}}"}
---
One line a night, from going to bed to getting up, filed under the morning it ends: start it when you go to bed and stop it when you get up, or write both times the next morning, such as `23:40..07:05`. Add how rested you feel from 1 to 5. Bedtime and wake time are the times of day the line starts and ends. A night with no line is left out, never counted as zero.

With the diary details, write the time it took to fall asleep (`to_sleep=`), the times you woke (`woke=`), the time awake in the night (`awake=`) and the time awake before getting up (`early=`). They are estimates, and time asleep is the night less all three. What might affect your sleep is ticked as `factors=`, such as `factors=coffee,screens`, and a word of your own is kept. A bedtime goal judges each night by when its line starts: a start from 18:00 up to the time you picked is in time. A wake time goal judges it by when its line ends, the same way. A nap is its own line with `nap=true`, kept out of the nightly goal and the nights' charts.
