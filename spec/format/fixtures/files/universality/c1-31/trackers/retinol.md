---
unicord: 1
type: tracker
id: "b92f35f8-e448-4c23-9deb-bf2f5126cbb5"
name: retinol
title: Retinol
value: {kind: check}
schedule:
  - {from: 2026-11-30, weekdays: [mon, thu]}
  - {from: 2026-12-14, weekdays: [mon, wed, fri]}
  - {from: 2026-12-28, daily: true}
metrics:
  ramp: {level: day, formula: "scan(lag(@skin-pm.irr_twice, 1), {p: 1, n: 0}, if(x, {p: max(1, acc.p - 1), n: 1}, if(acc.n >= 14 and acc.p < 3, {p: acc.p + 1, n: 1}, {p: acc.p, n: acc.n + 1})))"}
  phase: {level: day, formula: "ramp.p"}
rules:
  - {id: exfoliant-tonight, "on": entry, when: "count(entries(@exfoliant)[it.date == entry.date]) > 0", then: warn, say: "Exfoliant already used tonight"}
  - {id: drop-back, "on": day, when: "@skin-pm.irr_twice", then: notify, say: "Two irritated nights in a row: one phase back"}
---
