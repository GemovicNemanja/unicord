---
unicord: 1
type: template
name: daily-questions
title: Daily questions
summary: A few questions you write yourself, answered once a day in your own words.
icon: pencil
version: 1
pack: mind
of: tracker
params:
  name: {kind: text, max_length: 60, default: Daily questions, label: Name}
  question_1: {kind: text, max_length: 120, default: What went well today?, label: Question 1}
  question_2: {kind: text, max_length: 120, default: What would I do differently?, label: Question 2}
  question_3: {kind: text, max_length: 120, required: false, label: Question 3}
  morning_evening: {kind: check, default: false, label: Morning and evening, help: "Splits your questions into two times of day, each with its own row."}
  rate_day: {kind: check, default: false, label: Rate the day, help: "A 1 to 5 score with your answers, charted as a line."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
presets:
  gratitude:
    title: Gratitude
    summary: Three things you’re grateful for, written once a day.
    icon: heart
    params: {name: Gratitude, question_1: What am I grateful for today?, question_2: Who made today better?, question_3: What small thing went right?}
  five-minute-journal:
    title: Five-minute journal
    summary: A few lines in the morning and a few at night, about what you’re grateful for and how the day went.
    icon: file
    params: {name: Five-minute journal, question_1: What am I grateful for?, question_2: What would make today great?, question_3: What went well today?, morning_evening: true}
  evening-reflection:
    title: Evening reflection
    summary: A look back before bed at the best part of the day and what drained you.
    icon: recent
    params: {name: Evening reflection, question_1: What was the best part of today?, question_2: What drained me?, question_3: What will I do differently tomorrow?}
  dream-journal:
    title: Dream journal
    summary: What you remember of last night’s dreams, written when you wake.
    icon: crescent
    params: {name: Dream journal, question_1: What did I dream about?, question_2: How did it feel?}
tracker:
  title: "{{name}}"
  icon: pencil
  color: sky
  fields:
    part: {kind: choice, options: [morning, evening], label: Morning or evening, only_if: "{{morning_evening}}"}
    answer_1: {kind: text, multiline: true, label: "{{question_1}}"}
    answer_2: {kind: text, multiline: true, label: "{{question_2}}"}
    answer_3: {kind: text, multiline: true, label: "{{question_3}}", only_if: "{{question_3}}"}
    rating: {kind: scale, min: 1, max: 5, labels: {low: bad, high: great}, label: Rate the day, only_if: "{{rate_day}}"}
  computed:
    answers: {formula: "if(is_missing(answer_1), 0, 1) + if(is_missing(answer_2), 0, 1)", aggregate: sum, label: Answers, only_if: "!{{question_3}}"}
  metrics:
    answers: {level: day, formula: "answer_1 + answer_2 + answer_3", label: Answers, only_if: "{{question_3}}"}
  cardinality: {max: 1, per: day, only_if: "!{{morning_evening}}"}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  view: {chart: heatmap, period: quarter, tile: value}
examples:
  - '- 21:40 answer_1="A long walk after work" answer_2="Put my phone away earlier" answer_3="Dinner with my sister"'
  - '- 22:05 answer_1="Finished the shelf" rating=4'
  - '- 08:10 part=morning answer_1="Coffee in the sun"'
panels:
  - {chart: number, period: {rolling: "30d"}, stat: distinct_days, group_by: none, label: Days written}
  - {chart: heatmap, period: {rolling: "119d"}, bucket: day, field: answers, stat: sum, group_by: none, label: Answers a day}
  - {chart: line, period: {rolling: "30d"}, bucket: day, field: rating, stat: mean, group_by: none, trend: "sma:7", show: [coverage], label: Rate the day, only_if: "{{rate_day}}"}
---
Write your answers once a day, in your own words. Each answer stays a line of text in your file, and text is never charted; to change a question, edit its field’s `label`. What is charted is the days you wrote, how many answers each day holds and, when you rate the day, its rating from 1 (bad) to 5 (great). With morning and evening, you write twice a day and each entry says which it is (`part=morning` or `part=evening`). A day you skip is just a day off: it stays empty, never a zero.
