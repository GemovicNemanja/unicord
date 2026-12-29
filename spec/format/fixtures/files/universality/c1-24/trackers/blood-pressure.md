---
unicord: 1
type: tracker
id: "2c7bab5c-5539-457c-a4f0-dc3d0eeab33a"
name: blood-pressure
title: Blood pressure
sensitivity: sensitive
fields:
  sys: {kind: quantity, unit: mmHg, min: 60, max: 260, required: true, direction: down}
  dia: {kind: quantity, unit: mmHg, min: 30, max: 160, required: true, direction: down}
  pulse: {kind: quantity, unit: bpm}
  arm: {kind: choice, options: [left, right]}
  position: {kind: choice, options: [seated, standing, lying], default: seated}
  session: {kind: choice, options: [morning, evening], required: true}
primary: sys
aggregate: {sys: mean, dia: mean, pulse: mean}
cardinality: {max: 6, per: day}
define:
  "aha(s, d)": "if(s >= 140 mmHg or d >= 90 mmHg, 'stage 2', if(s >= 130 mmHg or d >= 80 mmHg, 'stage 1', if(s >= 120 mmHg, 'elevated', 'normal')))"
  "home_high(s, d)": "s >= 135 mmHg or d >= 85 mmHg"
metrics:
  protocol_sys: {formula: "mean(each(entries)[it.date > bucket_start()], sys)", unit: mmHg, precision: 1}
  protocol_dia: {formula: "mean(each(entries)[it.date > bucket_start()], dia)", unit: mmHg, precision: 1}
  all_sys: {formula: "mean(each(entries), sys)", unit: mmHg, precision: 1}
  all_dia: {formula: "mean(each(entries), dia)", unit: mmHg, precision: 1}
  readings: "count(each(entries)[it.date > bucket_start()])"
  category: "aha(protocol_sys, protocol_dia)"
  above_home: "home_high(protocol_sys, protocol_dia)"
rules:
  - {id: crisis, "on": entry, when: "sys > 180 mmHg or dia > 120 mmHg", then: notify, urgent: true, say: "Very high reading ({sys}/{dia}). Sit quietly and retake in 5 minutes"}
reminders: {ignore_quiet_hours: true}
---
