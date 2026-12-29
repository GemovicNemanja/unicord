---
unicord: 1
type: dashboard
id: "38c485c8-d37f-4865-86a9-5378e25eb6fe"
name: headache
title: Headache
panels:
  - {label: Headache days, tracker: migraine, stat: distinct_days, chart: bars, period: month}
  - {label: Migraine days, tracker: migraine, stat: distinct_days, where: "type == 'migraine'", chart: bars, period: month}
  - {label: Triptan days, tracker: headache-report, field: triptan_days, chart: number, period: month}
  - {label: Painkiller days, tracker: headache-report, field: simple_days, chart: number, period: month}
  - {label: Acute-medication days, tracker: headache-report, field: acute_days, chart: number, period: month}
  - {label: "2-hour response", tracker: migraine, field: response, chart: number, period: month}
  - {label: Medicine D, tracker: acute-meds, field: next_allowed, where: "med == 'medicine-d'", chart: table}
  - {label: Medicine D in 24 h, tracker: acute-meds, field: mg_24h, where: "med == 'medicine-d'", chart: number}
  - {label: Report, tracker: migraine, chart: table, period: month}
---
