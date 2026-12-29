---
unicord: 1
type: dashboard
id: "49359fc0-e480-4f57-89a3-c60266df7529"
name: training
title: Training
panels:
  - {label: Weekly TSS, tracker: rides, field: weekly_tss, chart: bars, period: week, window: 12}
  - {label: TSS per ride, tracker: rides, field: tss, chart: table, period: week}
  - {label: Km since chain lube, tracker: rides, field: km_since_lube, chart: number, size: s}
  - {label: FTP, tracker: ftp, chart: line, period: year}
---
