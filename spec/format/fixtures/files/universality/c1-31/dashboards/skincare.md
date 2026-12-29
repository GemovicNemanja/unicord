---
unicord: 1
type: dashboard
id: "e65f96d2-9f15-4c63-a870-cc8aff15433f"
name: skincare
title: Skincare
panels:
  - {label: AM routine, tracker: skin-am, field: done_share, chart: strip, period: week}
  - {label: PM routine, tracker: skin-pm, field: done_share, chart: strip, period: week}
  - {label: Retinol phase, tracker: retinol, field: phase, chart: number, period: day}
  - {label: Expiry, tracker: skin-products, field: days_left, chart: table, period: day, group_by: product, goal: fresh}
  - {label: SPF left, tracker: skin-am, field: spf_left, chart: number}
  - {label: SPF runs out, tracker: skin-am, field: spf_runs_out, chart: number}
  - {label: Retinol and exfoliant on one night, tracker: exfoliant, field: conflict, chart: strip, period: month}
---
