---
unicord: 1
type: tracker
id: "efee6839-cfbd-4bf6-bc97-d9749dbcf116"
name: per-item
title: Per item
created: 2022-01-11
value: {kind: count}
fields:
  thing: {kind: link, to: catalog, positional: true, required: true}
partition_by: thing
schedule:
  - {from: 2022-01-11, after_last_days: "= thing.every_days", due_window_days: 3}
goals:
  weekly: [{from: 2022-01-11, period: week, scope: pooled, measure: entries, at_least: 10}]
---
One series for each of the catalog's two hundred items.
