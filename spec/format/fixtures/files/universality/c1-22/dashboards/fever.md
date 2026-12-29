---
unicord: 1
type: dashboard
id: "9f94a81c-6663-4d29-9890-3a7e56daa219"
name: fever
title: Fever
panels:
  - {label: Medicine E allowed from, tracker: medicine-e, field: next_allowed, chart: table}
  - {label: Medicine E in 24 h, tracker: medicine-e, field: doses_24h, chart: table}
  - {label: Medicine B allowed from, tracker: medicine-b, field: next_allowed, chart: table}
  - {label: Medicine B in 24 h, tracker: medicine-b, field: doses_24h, chart: table}
  - {label: Child A °C, tracker: fever, field: value, where: "child == 'child-a'", chart: line, period: day}
  - {label: Child A °F, tracker: fever, field: temp_f, where: "child == 'child-a'", chart: line, period: day}
---
