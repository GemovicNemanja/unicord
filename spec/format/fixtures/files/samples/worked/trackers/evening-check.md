---
unicord: 1
type: tracker
id: "53d9a778-86c0-49e3-99f9-f6697612b2fe"
name: evening-check
title: Evening check-in
created: 2026-12-10
template: evening-check@1
value: {kind: scale, min: 1, max: 5, label: How was the day}
fields:
  went_well: {kind: text}
cardinality: {max: 1, per: day}
schedule: [{from: 2026-12-10, daily: true}]
---
A rating once a day, written in the evening, and what went well when something did.
