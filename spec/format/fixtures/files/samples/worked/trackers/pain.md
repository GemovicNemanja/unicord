---
unicord: 1
type: tracker
id: "87116d1f-f807-47c7-893d-74ee54df1033"
name: pain
title: Pain
created: 2026-12-01
template: body/pain@1
sensitivity: sensitive
value: {kind: scale, min: 0, max: 10, labels: {low: none, high: worst imaginable}}
option_sets:
  body: [head, neck, shoulder, upper_back, lower_back, chest, abdomen, hip, knee, ankle, wrist, hand]
fields:
  location: {kind: choice, multiple: true, options: $body, required: true}
  side: {kind: choice, options: [left, right, both, center]}
  quality: {kind: choice, multiple: true, options: [aching, sharp, burning, throbbing, stabbing, tingling], open: true}
  after: {kind: link, to: entry, label: Followed}
polarity: limit
---
Pain when it comes, with where and what it followed.
