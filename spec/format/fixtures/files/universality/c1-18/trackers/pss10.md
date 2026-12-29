---
unicord: 1
type: tracker
id: "dd98b699-cb08-4fe7-8abc-fa19a3aa2ee7"
name: pss10
title: Perceived Stress Scale (PSS-10)
sensitivity: sensitive
fields:
  q1: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 1"}
  q2: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 2"}
  q3: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 3"}
  q4: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 4"}
  q5: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 5"}
  q6: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 6"}
  q7: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 7"}
  q8: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 8"}
  q9: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 9"}
  q10: {kind: scale, min: 0, max: 4, labels: [never, almost never, sometimes, fairly often, very often], help: "PSS item 10"}
computed:
  total: {formula: "q1 + q2 + q3 + (4 - q4) + (4 - q5) + q6 + (4 - q7) + (4 - q8) + q9 + q10", label: PSS score}
  band: "if(is_missing(total), null, if(total <= 13, 'low', if(total <= 26, 'moderate', 'high')))"
  change: {formula: "total - prev(total)", label: Change from last}
primary: total
polarity: limit
cardinality: {max: 1, per: month}
schedule:
  - {from: 2026-11-01, count: 1, per: month, due_window_days: 3}
---
