---
unicord: 1
type: tracker
id: "628b83d2-3537-47c0-8ce6-8009cb65e467"
name: derived-02
title: Derived 02
created: 2021-12-16
log: false
primary: since_first
metrics:
  since_first: {level: now, formula: "days_since(@check-01)"}
  streak: {level: now, formula: "streak_current(@check-02)"}
---
Computed from other trackers; it has no logs of its own.
