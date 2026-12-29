---
unicord: 1
type: tracker
id: "285fbf38-7f41-4862-aa27-985317920aa5"
name: fasting
title: Fasting
timing: session
day: {attribute_to: end}
fields:
  during: {kind: choice, multiple: true, options: [black_coffee, water, tea], open: true, label: Had during the fast}
computed:
  length: {formula: "entry.dur", display: {format: "h:mm"}, label: Fast}
  goal_at: {formula: "entry.start + 16 h", label: "16 h reached at"}
  window: {formula: "next(entry.start) - entry.end", display: {format: "h:mm"}, label: Eating window after this fast}
aggregate: {length: max, window: max}
primary: length
metrics:
  fasting_since: {level: now, formula: "max(each(entries)[it.end == null], it.start)", label: Fasting since}
  elapsed: {level: now, formula: "now() - fasting_since", display: {format: "h:mm"}}
  goal_at_now: {level: now, formula: "fasting_since + 16 h", label: "16 h reached at"}
  to_goal: {level: now, formula: "max(goal_at_now - now(), 0 min)", display: {format: "h:mm"}, label: Time to goal}
goals:
  fast: [{from: 2026-12-01, period: day, field: length, at_least: "16 h"}]
  window: [{from: 2026-12-01, period: day, field: window, at_most: "8 h"}]
streak: {enabled: true, unit: day, threshold: "goal:fast"}
rules:
  - {id: sixteen, when: "now() >= goal_at_now", then: notify, say: "16 hours since {clock(fasting_since)}"}
records:
  - {of: length, best: max, level: entry}
actions:
  - {id: start-fast, label: Start fast, start: true}
---
