---
unicord: 1
type: tracker
id: "2a84bb9c-5919-404f-917c-8cf34a73987c"
name: water
title: Water
icon: droplet
created: 2026-12-01
value: {kind: quantity, dimension: volume, unit: mL, presets: ["1 glass", "1 mug", "1 bottle"]}
units: {glass: "250 mL", mug: "300 mL", bottle: "750 mL"}
fields:
  drink: {kind: choice, options: [water, sparkling, herbal_tea, coffee, black_tea], default: water}
computed:
  counted: {formula: "value * case(drink, 'coffee', 0, 'black_tea', 0, 1)", unit: mL, label: Counted}
define:
  "water_target(w, trained)": "35 mL/kg * w + if(trained, 500 mL, 0 mL)"
metrics:
  target: {level: day, formula: "water_target(asof(@weight, 30), count(entries(@gym)[it.date == bucket_start()]) > 0)", unit: mL, label: Target}
primary: counted
aggregate: {counted: sum}
day: {rollover: "04:00"}
schedule: [{from: 2026-12-01, daily: true}]
goals:
  daily: [{from: 2026-12-01, period: day, field: counted, at_least: "= target"}]
rules:
  - id: half-by-two
    when: "now() >= datetime(today(), clock('14:00')) and now() < datetime(today(), clock('21:00')) and sum_since(counted, today()) < 0.5 * value_on(target, today())"
    then: notify
    say: "{sum_since(counted, today())} of {value_on(target, today())}: under half"
view: {chart: bars, period: week, tile: progress, display_unit: mL}
actions:
  - {id: glass, label: Glass, value: "1 glass", fields: {drink: water}}
  - {id: mug, label: Mug, value: "1 mug", fields: {drink: water}}
  - {id: bottle, label: Bottle, value: "1 bottle", fields: {drink: water}}
  - {id: sparkling, label: Sparkling, value: "1 glass", fields: {drink: sparkling}}
---
