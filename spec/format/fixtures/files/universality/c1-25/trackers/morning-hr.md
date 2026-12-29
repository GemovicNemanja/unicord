---
unicord: 1
type: tracker
id: "ee3d73a1-4f99-4603-9ac1-4e1579b2fde0"
name: morning-hr
title: Morning RHR and HRV
sensitivity: sensitive
fields:
  rhr: {kind: quantity, unit: bpm, min: 25, max: 200, label: Resting HR}
  hrv: {kind: quantity, unit: ms, min: 1, max: 300, label: HRV (RMSSD)}
  device: {kind: choice, options: [garmin, oura], required: true}
cardinality: {max: 2, per: day}
computed:
  rhr_used: {formula: "if(device == 'garmin', rhr, null)", unit: bpm, aggregate: mean}
  hrv_used: {formula: "if(device == 'oura', hrv, null)", unit: ms, aggregate: mean}
primary: rhr_used
metrics:
  rhr_base: {level: day, formula: "lag(mean(rhr_used, 7), 1)", unit: bpm, precision: 1}
  hrv_base: {level: day, formula: "lag(mean(hrv_used, 7), 1)", unit: ms, precision: 1}
  rhr_delta: {level: day, formula: "rhr_used - rhr_base", unit: bpm, precision: 1}
  hrv_change: {level: day, formula: "hrv_used / hrv_base - 1", unit: "%", precision: 1}
  rhr_flag: {level: day, formula: "rhr_used >= rhr_base + 5 bpm"}
  hrv_flag: {level: day, formula: "hrv_used < hrv_base * 0.8"}
  flag: {level: day, formula: "if(rhr_flag and hrv_flag, format('RHR +{0}, HRV {1}', rhr_delta, hrv_change), if(rhr_flag, format('RHR +{0}', rhr_delta), if(hrv_flag, format('HRV {0}', hrv_change), null)))"}
  flagged_today: {level: now, period: day, formula: "rhr_flag or hrv_flag"}
rules:
  - {id: go-easy, when: "coalesce(flagged_today, false)", then: notify, say: "Go easy today: {flag}"}
goals:
  rhr-band: [{from: 2026-12-01, period: day, field: rhr_used, at_most: "= rhr_base + 5 bpm"}]
  hrv-band: [{from: 2026-12-01, period: day, field: hrv_used, at_least: "= hrv_base * 0.8"}]
view: {chart: line, period: month}
---
