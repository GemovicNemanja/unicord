---
unicord: 1
type: tracker
id: "5bc8fca4-2de2-47c0-aceb-9a31672f641d"
name: cycle
title: Cycle
sensitivity: sensitive
fields:
  flow: {kind: choice, options: [spotting, light, medium, heavy], ordered: true}
  symptoms: {kind: choice, multiple: true, options: [cramps, bloating, headache, breast_tenderness, acne], open: true}
  cramps: {kind: scale, min: 0, max: 3, labels: [none, mild, moderate, severe]}
  mood: {kind: scale, min: -2, max: 2}
cardinality: {max: 1, per: day}
computed:
  bleeding: "if(index(flow) >= 1, 1, null)"
  start: "index(flow) >= 1 and coalesce(days_between(prev(entry.date, index(flow) >= 1), entry.date), 999) > 7"
  cycle_len: "if(start, days_between(prev(entry.date, start), entry.date), null)"
  cycle_start: "if(start, entry.date, prev(entry.date, start))"
  run: "if(index(flow) >= 1, coalesce(if(days_between(prev(entry.date), entry.date) == 1, prev(run), 0), 0) + 1, 0)"
  period_day: "run > 0 and run == days_between(cycle_start, entry.date) + 1"
metrics:
  cycle_day: {level: day, formula: "days_since(start) + 1"}
  mean_len: {level: now, formula: "mean(recent(each(entries)[start], 6), cycle_len)", precision: 1, help: "mean of the last six cycle lengths"}
  next_start: {level: now, formula: "add_days(today(), round(mean_len, 0) - days_since(start))"}
  ovulation: {level: now, formula: "add_days(next_start, -14)", help: "Estimate only. Not contraception."}
  fertile_from: {level: now, formula: "add_days(next_start, -19)"}
  fertile_to: {level: now, formula: "add_days(next_start, -13)"}
  fertile: {level: now, formula: "format('{0} to {1}', fertile_from, fertile_to)", help: "Estimate only. Not contraception."}
rules:
  - {id: late, when: "days_between(last(each(entries)[start], it.date), today()) >= round(mean_len, 0) + 3", then: notify, say: "Period is {days_since(start) - round(mean_len, 0)} days later than predicted"}
widget_controls: none
---
