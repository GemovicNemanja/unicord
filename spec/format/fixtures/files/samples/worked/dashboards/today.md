---
unicord: 1
type: dashboard
id: "af94d118-7aae-4d6a-9d80-465a163b78f6"
name: today
title: Today
icon: sun
description: What the day needs, at a glance.
period: day
order: 1
panels:
  - {tracker: water, chart: progress, goal: daily, show: [remaining, streak], size: s, on: [menu, widget]}
  - {tracker: meditation, chart: strip, period: week, show: [streak]}
  - {source: due, chart: table}
  - {tracker: weight, field: trend, chart: line, period: {rolling: 90d}, bucket: day, goal: target}
  - {tracker: sleep, chart: bars, period: week, bucket: day, on: [window]}
  - {tracker: spending, chart: bars, period: month, bucket: week, group_by: category}
  - {tracker: reading, source: partitions, columns: [{field: value.to, stat: last, label: Page}, {field: remaining, stat: last}], limit: 10}
  - {tracker: evening-check, chart: line, period: {rolling: 14d}, size: m, span: 6}
---
The dashboard the menu shows.
