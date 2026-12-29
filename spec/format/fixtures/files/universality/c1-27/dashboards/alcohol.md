---
unicord: 1
type: dashboard
id: "4e307692-835c-4f0b-bfd1-64c9bad5f1d1"
name: alcohol
title: Alcohol
panels:
  - {label: Units this week, tracker: alcohol, field: units, chart: progress, period: week, goal: weekly}
  - {label: Drink-free days, tracker: alcohol, field: units, chart: strip, period: week, goal: dry-day}
  - {label: Units per night, tracker: alcohol, field: units, chart: bars, period: week, goal: session}
  - {label: Spend, tracker: alcohol, field: spend, chart: bars, period: week, stat: sum}
  - {label: US standard drinks, tracker: alcohol, field: us_drinks, chart: number, period: week}
---
