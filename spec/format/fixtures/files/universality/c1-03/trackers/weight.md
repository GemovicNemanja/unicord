---
unicord: 1
type: tracker
id: "c4e8ab3a-5381-4849-8d07-eb5c9f103491"
name: weight
title: Weight
created: 2026-11-01
value: {kind: quantity, dimension: mass, unit: kg, precision: 1}
fields:
  conditions: {kind: choice, multiple: true, options: [after_bathroom, clothed], open: true}
stock_flow: stock
aggregate: first
computed:
  lb: {formula: "convert(value, 'lb')", unit: lb, precision: 1, label: Pounds}
metrics:
  trend: {level: day, formula: "ema(value, alpha: 0.1, fill: 'skip')", unit: kg, precision: 2}
  weekly_rate: {level: day, formula: "(trend - lag(trend, 28)) / 4", unit: kg, precision: 2, label: Trend change per week}
  goal_date: {level: day, formula: "if(weekly_rate < 0 kg, add_days(bucket_start(), round((trend - 85 kg) / abs(weekly_rate) * 7, 0)), null)", label: Reaches 85 kg}
view: {chart: line, period: month, tile: value}
---
