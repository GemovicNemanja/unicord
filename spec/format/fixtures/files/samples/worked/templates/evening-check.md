---
unicord: 1
type: template
id: "cfe46254-cdb4-43e4-8ee4-1bdf2f06bf06"
name: evening-check
title: Evening check-in
summary: One rating at the end of the day, with what went well.
version: 1
of: tracker
params:
  best: {kind: count, min: 3, max: 10, default: 5, label: Best rating}
tracker:
  title: Evening check-in
  value: {kind: scale, min: 1, max: "{{best}}", label: How was the day}
  fields:
    went_well: {kind: text}
  cardinality: {max: 1, per: day}
  schedule: [{from: "{{created}}", daily: true}]
examples:
  - "- 21:40 4 went_well=\"finished the draft\""
  - "- 22:05 2"
  - "- skipped // away"
---
A rating once a day, written in the evening, and what went well when something did.
