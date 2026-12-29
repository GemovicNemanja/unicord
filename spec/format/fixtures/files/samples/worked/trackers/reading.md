---
unicord: 1
type: tracker
id: "a8666035-d696-4caf-9111-be2f3eac2a82"
name: reading
title: Reading
created: 2026-12-01
template: learning-and-work/reading@1
timing: session
value: {kind: position, unit: page, run_by: book, of: book.length, backwards: new_run}
fields:
  book: {kind: link, to: books, positional: true, required: true}
  state: {kind: choice, options: [started, paused, finished, dnf], state_of: book, terminal: [finished, dnf]}
  rating: {kind: scale, min: 1, max: 5, step: 0.5}
partition_by: book
computed:
  remaining: "value.of - value.to"
metrics:
  speed: {formula: "ratio(value.delta, dur, 28)", unit: page/h}
  finish: "eta(value.to, value.of, 14)"
goals:
  books-2027: [{from: 2027-01-01, period: year, scope: pooled, measure: distinct, field: book, where: "state == 'finished'", at_least: 30}]
---
Reading sessions, with the pages read.
