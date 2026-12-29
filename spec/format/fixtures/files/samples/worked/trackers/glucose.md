---
unicord: 1
type: tracker
id: "1c074083-2796-4942-b601-661abfaa02a9"
name: glucose
title: Glucose
created: 2026-12-01
template: body/glucose@1
sensitivity: sensitive
value: {kind: quantity, unit: mg/dL, convert: {"1 mmol/L": "18.016 mg/dL"}}
fields:
  context: {kind: choice, options: [fasting, before_meal, after_meal, bedtime, night]}
aggregate: mean
metrics:
  in_range: {formula: "share(value >= 70 mg/dL and value <= 180 mg/dL)", unit: "%"}
  lows: "count(value < 70 mg/dL)"
---
Every reading, from the sensor or a fingerstick.
