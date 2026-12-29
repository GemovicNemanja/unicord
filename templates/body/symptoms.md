---
unicord: 1
type: template
name: symptoms
title: Symptoms
summary: Each symptom you name, rated from 0 to 10 when it comes, such as headache or pain.
icon: bandage
version: 3
pack: body
of: tracker
params:
  symptoms: {kind: list, of: {kind: choice, open: true}, default: "headache,fatigue", label: Symptoms, help: "The ones you want to rate, separated by commas. Add more any time."}
  triggers: {kind: check, default: false, label: Triggers, help: "Food, sleep, weather or stress, from your own list."}
  treatments: {kind: check, default: false, label: Treatments, help: "What you took or did, and whether it helped."}
  location: {kind: check, default: false, label: Where in the body, help: Pick a spot for each rating.}
  crash_days: {kind: check, default: false, label: Crash days, help: "Mark a bad day, to help you pace yourself."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: Symptoms
  icon: bandage
  color: purple
  sensitivity: sensitive
  value: {kind: scale, min: 0, max: 10, labels: {low: none, high: worst}}
  fields:
    symptom: {kind: choice, options: "{{symptoms}}", open: true, required: true, label: Symptom}
    location: {kind: choice, multiple: true, options: [head, neck, back, chest, stomach, joints], open: true, label: Where, only_if: "{{location}}"}
    triggers: {kind: choice, multiple: true, options: [stress, poor_sleep, food, alcohol, weather, screens, exercise], open: true, label: Possible triggers, only_if: "{{triggers}}"}
    treatment: {kind: text, label: Treatment taken, only_if: "{{treatments}}"}
    helped: {kind: check, label: It helped, only_if: "{{treatments}}"}
    crash: {kind: check, default: false, label: Crash day, only_if: "{{crash_days}}"}
  partition_by: symptom
  aggregate: max
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  quick_log: [symptom, value]
  view: {chart: line, period: month, tile: value}
examples:
  - "- 15:00 6 symptom=headache triggers=poor_sleep"
  - '- 21:30 3 symptom=headache treatment="a pain reliever" helped=true'
  - "- 10:00 4 symptom=pain location=back"
panels:
  - {chart: bars, period: {rolling: "180d"}, bucket: month, stat: distinct_days, label: Days with each symptom}
  - {chart: line, period: {rolling: "90d"}, bucket: day, show: [coverage]}
  - {source: entries, period: {rolling: "90d"}, group_by: symptom, columns: [{id: days, field: value, stat: distinct_days, label: Days}, {id: average, field: value, stat: mean, label: Average}, {id: worst, field: value, stat: max, label: Worst}], chart: table, label: Summary for a doctor}
---
One line when a symptom comes or changes: the symptom and how bad it is from 0 (none) to 10 (worst). Name your own symptoms, such as `symptom=tinnitus`, and write each the same way every time, since each name is tracked on its own. Where it is, what may have set it off, what you took and whether it helped are optional, each once you turn it on. A day without a line is unknown, not symptom-free.
