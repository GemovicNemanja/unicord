---
unicord: 1
type: tracker
id: "f5b50158-d70d-43aa-8f9c-8cb9002f8f5e"
name: weather
title: Weather
created: 2026-12-01
template: life/weather@1
fields:
  temp: {kind: quantity, unit: degC}
  low_high: {kind: range, of: {kind: quantity, unit: degC}}
  sky: {kind: choice, multiple: true, options: [sunny, cloudy, overcast, rain, snow, fog, wind, storm]}
  pressure: {kind: quantity, unit: hPa}
primary: temp
aggregate: {temp: mean, pressure: mean}
cardinality: {max: 3, per: day}
---
Notes on the weather outside, up to three a day.
