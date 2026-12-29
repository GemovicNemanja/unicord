---
unicord: 1
type: tracker
id: "2f392c3d-b4a2-4da3-af7e-596da60407f5"
name: language
title: Language learning
created: 2026-12-01
template: learning-and-work/language@1
timing: session
value: {kind: duration}
fields:
  language: {kind: choice, options: [spanish, japanese], open: true}
  activity: {kind: choice, options: [anki, lesson, podcast, reading, conversation, writing], open: true}
  reviews: {kind: count, unit: card}
  new_words: {kind: count, unit: word}
partition_by: language
aggregate: {value: union_duration}
goals:
  weekly-spanish: [{from: 2026-12-01, period: week, for: spanish, at_least: "5h"}]
---
Time spent on each language, whatever the activity.
