---
unicord: 1
type: tracker
id: "bbfa50e4-7d3d-4e6e-b788-15dfbc19469b"
name: exfoliant
title: Exfoliant
value: {kind: check}
schedule: [{from: 2026-11-30, weekdays: [sat], while: "d <= date('2026-12-27')"}]
metrics:
  conflict: {level: day, formula: "any(value) and any(@retinol.value)"}
rules:
  - {id: retinol-tonight, "on": entry, when: "count(entries(@retinol)[it.date == entry.date]) > 0", then: warn, say: "Retinol tonight: skip the exfoliant"}
---
