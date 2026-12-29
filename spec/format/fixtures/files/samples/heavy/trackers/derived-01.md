---
unicord: 1
type: tracker
id: "599bf4cc-5a87-4d14-a7a0-fd9798b4f6a5"
name: derived-01
title: Derived 01
created: 2021-12-16
log: false
metrics:
  value: {formula: "sum(@amount-01) + sum(@amount-04)", unit: mL}
  smooth: {level: day, formula: "sma(@amount-01.trend, 7)", unit: mL}
---
Computed from other trackers; it has no logs of its own.
