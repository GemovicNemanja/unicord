---
unicord: 1
type: template
name: mood
title: Mood
summary: How you feel, from awful to great, with a note or a tag when you want one.
icon: smile
version: 4
pack: health
of: tracker
params:
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: Mood
  icon: smile
  color: fuchsia
  value: {kind: scale, min: 1, max: 5, labels: [awful, bad, okay, good, great]}
  fields:
    energy: {kind: scale, min: 1, max: 5, labels: [drained, low, okay, good, high], label: Energy}
  entry_tags: {open: true}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: awful, label: Awful, value: 1}
    - {id: bad, label: Bad, value: 2}
    - {id: okay, label: Okay, value: 3}
    - {id: good, label: Good, value: 4}
    - {id: great, label: Great, value: 5}
  view: {chart: heatmap, period: year, tile: strip}
examples:
  - "- 09:30 4 #walk // slept well"
  - "- 21:00 2 energy=2 #work"
panels:
  - {chart: heatmap, period: year, bucket: day, label: Year in pixels}
  - {chart: line, period: month, bucket: day, stat: mean, show: [coverage]}
  - {source: entries, period: {rolling: "30d"}, group_by: value, columns: [{id: times, field: value, stat: count, label: Times}], chart: bars, label: How often each}
  - {source: entries, period: {rolling: "90d"}, group_by: {expr: "entry.tags"}, columns: [{id: mood, field: value, stat: mean, label: Mood}, {id: days, field: value, stat: distinct_days, label: Days}], sort: "days desc", chart: table, label: On days with each tag}
---
Tap how you feel, from 1 (awful) to 5 (great), as often as you like; a day's mood is the mean of its taps. Add a note after `//`, a tag for what you did (`#walk`, `#work`), or your energy from 1 to 5, when you want to.
