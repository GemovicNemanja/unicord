---
unicord: 1
type: dashboard
id: "14f170fd-f94e-4cf2-8262-5382236840a5"
name: physio
title: Physio
panels:
  - {label: Strengthening sets, tracker: physio, field: str_done, chart: progress, period: week, goal: strength-sets}
  - {label: Stretch days, tracker: physio, field: stretched, chart: strip, period: week}
  - {label: Pain after, tracker: physio, field: pain_after, chart: line, period: month}
  - {label: Pain before, tracker: physio, field: pain_before, chart: line, period: month}
  - {label: Flares, tracker: physio, field: flare, chart: table, period: month}
  - {label: Wall-sit target, tracker: physio, field: ws_next, chart: number, period: day}
  - {label: Next progression from, tracker: physio, field: next_step_from, chart: table}
  - {label: Today's exercises, chart: table, tracker: physio, source: items(hep), where: "weekday_name(today()) in days", columns: [{id: sets, expr: "sets"}, {id: reps, expr: "reps"}, {id: hold, expr: "hold"}, {id: per_side, expr: "per_side"}, {id: side, expr: "side"}, {id: band, expr: "band"}]}
  - {label: Sets done today, tracker: physio, field: done_today, chart: bars}
---
