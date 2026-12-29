---
unicord: 1
type: tracker
id: "f59518c1-a286-41d5-94fe-fa77874cd16d"
name: coffee-tasting
title: Coffee tasting
created: 2026-12-01
template: life/coffee-tasting@1
fields:
  coffee: {kind: link, to: coffees, positional: true, required: true}
  method: {kind: choice, options: [espresso, v60, aeropress, french_press, moka], open: true}
  dose: {kind: quantity, dimension: mass, unit: g}
  yield: {kind: quantity, dimension: mass, unit: g}
  brew_time: {kind: duration}
  grind: {kind: count, label: Grinder setting}
  score: {kind: scale, min: 1, max: 10, step: 0.5}
  notes: {kind: list, of: {kind: text}}
computed:
  ratio: {formula: "yield / dose", precision: 1}
  rest_days: "days_between(coffee.roasted, entry.date)"
primary: score
records:
  - {of: score, best: max, level: entry, group_by: coffee}
actions:
  - {id: usual-v60, label: Usual V60, repeat: {last: true, where: "method == 'v60'"}}
---
Every cup brewed and scored.
