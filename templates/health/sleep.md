---
unicord: 1
type: template
name: sleep
title: Sleep
summary: When you went to bed and woke up, and how rested you feel, against a nightly goal.
icon: crescent
version: 5
pack: health
of: tracker
params:
  nightly_goal: {kind: duration, default: "8h", label: Goal}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: Sleep
  icon: crescent
  color: indigo
  timing: session
  day: {attribute_to: end}
  primary: dur
  fields:
    rested: {kind: scale, min: 1, max: 5, labels: [exhausted, tired, okay, rested, great], label: How rested}
    woke: {kind: count, label: Times woken}
    to_sleep: {kind: duration, label: Time to fall asleep}
    asleep: {kind: duration, label: Time asleep}
    nap: {kind: check, default: false, label: Nap}
  computed:
    bedtime: {formula: "if(nap, null, mod(hour(entry.start) * 60 + minute(entry.start) - 1080, 1440) * 1 min)", label: "Bedtime, after 18:00"}
    wake: {formula: "if(nap, null, (hour(entry.end) * 60 + minute(entry.end)) * 1 min)", label: "Wake time, after midnight"}
    efficiency: {formula: "asleep / entry.dur", unit: "%", label: Sleep efficiency}
  metrics:
    bedtime_spread: {formula: "sd(bedtime, days: 14)", label: Bedtime varies by}
    wake_spread: {formula: "sd(wake, days: 14)", label: Wake time varies by}
  goals:
    nightly: [{from: "{{created}}", period: day, field: dur, where: "not nap", at_least: "{{nightly_goal}}"}]
  streak: {enabled: "{{show_streak}}", threshold: "goal:nightly", skip: pause, excused: pause, never_miss_twice: true}
  quick_log: [rested]
  view: {chart: bars, period: week, tile: value, trend: "sma:7"}
examples:
  - "- 23:40..07:05 rested=4"
  - "- 00:15..06:30 rested=2 woke=2 // late coffee"
panels:
  - {chart: number, period: day, where: "not nap", label: Last night}
  - {chart: bars, period: {rolling: "14d"}, bucket: day, where: "not nap", goal: nightly, trend: "sma:7", show: [coverage]}
  - {chart: number, period: {rolling: "14d"}, field: bedtime_spread}
  - {chart: number, period: {rolling: "14d"}, field: wake_spread}
  - {chart: line, period: {rolling: "30d"}, bucket: day, field: rested}
---
One line a night, from going to bed to getting up, filed under the morning it ends: start it when you go to bed and stop it when you get up, or write both times the next morning. Add how rested you feel from 1 to 5. Times woken, time to fall asleep and time asleep are estimates, and optional; a nap is `nap=true` and stays out of the nightly goal. Bedtime and wake time vary by how far they spread over the last 14 nights, naps left out.
