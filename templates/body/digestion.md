---
unicord: 1
type: template
name: digestion
title: Digestion
summary: Each time you go, tap the type that matches, 1 to 7, described in plain words.
icon: heart
version: 1
pack: body
of: tracker
params:
  log_with: {kind: choice, options: [buttons, list], labels: {buttons: Seven buttons, list: One list}, default: buttons, label: Log with}
  types: {kind: list, of: {kind: text, max_length: 24}, min_items: 7, max_items: 7, default: '"hard lumps",lumpy,cracked,smooth,"soft pieces",mushy,watery', label: Types, help: "Plain words for the usual 1 to 7 scale, from hardest to loosest. Rename any of them."}
  urgency: {kind: check, default: false, label: Urgency, help: "A yes or no on each entry: did it come on suddenly."}
  pain_and_bloating: {kind: check, default: false, label: Pain and bloating, help: "Each 0 to 10, charted as two lines."}
  what_you_ate: {kind: check, default: false, label: What you ate, help: "Pick from foods you name, on any entry. Shown next to the other charts, never as a cause."}
  foods: {kind: list, of: {kind: choice, open: true}, default: "dairy,spicy,coffee", label: Foods, help: "The ones you want to pick from, separated by commas. Add more any time."}
  blood: {kind: check, default: false, label: Blood, help: "A yes or no on each entry. It only records; it says nothing about what it means."}
  note: {kind: check, default: false, label: A note, help: A line of your own on each entry.}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
ask_if:
  foods: "{{what_you_ate}}"
tracker:
  title: Digestion
  icon: heart
  color: green
  value: {kind: scale, min: 1, max: 7, labels: "{{types}}", label: Type}
  fields:
    urgency: {kind: check, label: Came on suddenly, only_if: "{{urgency}}"}
    pain: {kind: scale, min: 0, max: 10, labels: {low: none, high: worst}, label: Pain, only_if: "{{pain_and_bloating}}"}
    bloating: {kind: scale, min: 0, max: 10, labels: {low: none, high: worst}, label: Bloating, only_if: "{{pain_and_bloating}}"}
    ate: {kind: choice, multiple: true, options: "{{foods}}", open: true, label: What you ate, only_if: "{{what_you_ate}}"}
    blood: {kind: check, label: Blood, only_if: "{{blood}}"}
    note: {kind: text, max_length: 200, label: Note, only_if: "{{note}}"}
  polarity: neutral
  aggregate: count
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: type-1, label: "1", value: 1, only_if: "{{log_with}} == buttons"}
    - {id: type-2, label: "2", value: 2, only_if: "{{log_with}} == buttons"}
    - {id: type-3, label: "3", value: 3, only_if: "{{log_with}} == buttons"}
    - {id: type-4, label: "4", value: 4, only_if: "{{log_with}} == buttons"}
    - {id: type-5, label: "5", value: 5, only_if: "{{log_with}} == buttons"}
    - {id: type-6, label: "6", value: 6, only_if: "{{log_with}} == buttons"}
    - {id: type-7, label: "7", value: 7, only_if: "{{log_with}} == buttons"}
  quick_log: [value]
  view: {chart: bars, period: month, tile: value}
examples:
  - "- 08:10 4"
  - "- 13:40 6"
  - '- 19:30 5 urgency=true pain=1 bloating=3 ate=dairy,spicy blood=false note="after a late dinner"'
panels:
  - {chart: bars, period: {rolling: "30d"}, bucket: day, show: [coverage], label: Times a day}
  - {chart: bars, period: {rolling: "56d"}, bucket: week, group_by: value, label: Mix of types}
  - {chart: line, period: {rolling: "30d"}, bucket: day, field: bloating, stat: mean, show: [coverage], label: Bloating, only_if: "{{pain_and_bloating}}"}
  - {chart: line, period: {rolling: "30d"}, bucket: day, field: pain, stat: mean, show: [coverage], label: Pain, only_if: "{{pain_and_bloating}}"}
---
One line each time you go: tap the type that matches, from 1 (hard lumps) to 7 (watery), or write its number, such as `4`. The names are plain words for the usual 1 to 7 scale, and you can rename any of them; no type is marked good or bad. A day counts how many times you went, and a day without a line is unknown, never zero. Whether it came on suddenly, pain and bloating from 0 to 10, what you ate, blood and a note are optional, each once you turn it on. These only record what you write: nothing here says what a type, a food or blood means.
