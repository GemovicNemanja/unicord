---
unicord: 1
type: tracker
id: "65f25663-e901-4963-bb40-0f7bb5abd439"
name: caffeine
title: Caffeine
value: {kind: quantity, dimension: volume, unit: mL, units_from: drink, label: Size}
fields:
  drink: {kind: link, to: drinks, positional: true, required: true}
  item_mg: {kind: quantity, unit: mg, snapshot: {from: drink, field: caffeine}}
  item_per: {kind: quantity, unit: mL, snapshot: {from: drink, field: per}}
define:
  "remaining(dose, t, at, half)": "if(at >= t, dose * 0.5 ^ ((at - t) / half), dose * 0)"
computed:
  caffeine: {formula: "item_mg * value / item_per", unit: mg, precision: 1, aggregate: sum}
  late: "entry.when > datetime(entry.date, clock('14:00'))"
  at_bed: {formula: "remaining(caffeine, entry.when, datetime(entry.date, clock('23:00')), 5 h)", unit: mg, precision: 1, aggregate: sum}
primary: caffeine
polarity: limit
day: {empty: zero}
metrics:
  bedtime_level: {level: day, formula: "sum(at_bed)", unit: mg, precision: 1}
  one_more_now: {level: now, period: day, unit: mg, precision: 1, label: "One more espresso now, at 23:00", formula: "sum(at_bed) + remaining(lookup(drinks, 'espresso', 'caffeine'), now(), datetime(today(), clock('23:00')), 5 h)"}
goals:
  limit: [{from: 2026-12-01, period: day, field: caffeine, at_most: "400 mg"}]
  cutoff: [{from: 2026-12-01, period: day, measure: entries, where: "late", at_most: 0}]
rules:
  - {id: after-cutoff, "on": entry, when: "late", then: warn, say: "After the 14:00 cutoff"}
  - {id: over-400, "on": entry, when: "sum(each(entries)[it.date == entry.date].caffeine) > 400 mg", then: warn, say: "{sum(each(entries)[it.date == entry.date].caffeine)} today, over 400 mg"}
actions:
  - {id: espresso, label: Espresso, value: "1 shot", fields: {drink: espresso}}
  - {id: double, label: Double, value: "2 shot", fields: {drink: espresso}}
  - {id: drip-mug, label: Drip 355, value: "355 mL", fields: {drink: drip-coffee}}
---
