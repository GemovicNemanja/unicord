---
unicord: 1
type: tracker
id: "c4dfa303-ecfa-4ebb-98d1-c783e79c18e1"
name: desk
title: Desk
value: {kind: choice, options: [standing, sitting, away], required: true}
computed:
  ws: "datetime(entry.date, clock('09:00'))"
  we: "datetime(entry.date, clock('17:30'))"
  ends: "min(coalesce(next(entry.when), we), we)"
  in_work: "max(0 min, ends - max(entry.when, ws))"
  stand: {formula: "if(value == 'standing', in_work, 0 min)", aggregate: sum}
  bout: "if(value == 'sitting', in_work, null)"
primary: stand
metrics:
  lead: {level: day, formula: "if(weekday(bucket_end()) <= 5, max(0 min, min(coalesce(first(each(entries), it.when), datetime(bucket_end(), clock('17:30'))), datetime(bucket_end(), clock('17:30'))) - datetime(bucket_end(), clock('09:00'))), null)"}
  sitting: {level: day, formula: "lead + sum(bout)"}
  long_bouts: {level: day, formula: "count(each(entries)[bout > 50 min]) + if(lead > 50 min, 1, 0)"}
goals:
  stand-2h: [{from: 2026-12-07, period: day, field: stand, at_least: "2h"}]
  no-long-sits: [{from: 2026-12-07, period: day, field: long_bouts, at_most: 0}]
rules:
  - {id: same-state, "on": entry, when: "value == prev(value) and entry.date == prev(entry.date)", then: warn, say: "Already {value}"}
actions:
  - {id: stand, label: Stand, value: standing}
  - {id: sit, label: Sit, value: sitting}
  - {id: away, label: Away, value: away}
---
