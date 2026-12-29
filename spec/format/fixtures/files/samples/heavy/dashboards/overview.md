---
unicord: 1
type: dashboard
id: "405db18c-ba6a-4aa0-aacd-abd09baa6393"
name: overview
title: Overview
period: month
order: 1
panels:
  - {tracker: amount-01, chart: bars, period: week, bucket: day, goal: daily}
  - {tracker: check-01, chart: strip, period: month, show: [streak]}
  - {tracker: night, chart: line, period: {rolling: 30d}, bucket: day}
  - {tracker: rounds, chart: bars, period: year, bucket: month, compare: previous_period}
  - {tracker: per-item, source: partitions, columns: [{field: value, stat: sum}], sort: "value desc", limit: 20}
  - {tracker: derived-02, field: since_first, chart: number}
  - {trackers: [level-01, level-02, level-03], chart: line, period: quarter, bucket: week}
---
A dashboard over the busiest trackers.
