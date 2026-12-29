---
unicord: 1
type: tracker
id: "2876faa8-4829-439c-9af4-ad02f74052a0"
name: measurements
title: Body measurements
created: 2026-11-01
sensitivity: sensitive
cardinality: {max: 1, per: month}
fields:
  person: {kind: link, to: people, default: person-a}
  waist: {kind: quantity, dimension: length, unit: cm, precision: 1, label: Waist at navel}
  hips: {kind: quantity, dimension: length, unit: cm, precision: 1, label: Hips at widest}
  chest: {kind: quantity, dimension: length, unit: cm, precision: 1}
  neck: {kind: quantity, dimension: length, unit: cm, precision: 1}
  arm_r: {kind: quantity, dimension: length, unit: cm, precision: 1}
  arm_l: {kind: quantity, dimension: length, unit: cm, precision: 1}
  thigh_r: {kind: quantity, dimension: length, unit: cm, precision: 1}
  thigh_l: {kind: quantity, dimension: length, unit: cm, precision: 1}
  front: {kind: file, accept: [jpg, jpeg, heic, png]}
  side: {kind: file, accept: [jpg, jpeg, heic, png]}
  back: {kind: file, accept: [jpg, jpeg, heic, png]}
define:
  "navy_bf_f(w, h, n, ht)": "163.205 * log10(number(w + h - n, 'inch')) - 97.684 * log10(number(ht, 'inch')) - 78.387"
computed:
  d_waist: {formula: "waist - prev(waist)", unit: cm}
  d_hips: {formula: "hips - prev(hips)", unit: cm}
  d_chest: {formula: "chest - prev(chest)", unit: cm}
  whtr: {formula: "waist / person.height", precision: 3, label: Waist-to-height}
  whr: {formula: "waist / hips", precision: 3, label: Waist-to-hip}
  whtr_flag: "whtr >= 0.5"
  whr_flag: "whr >= 0.85"
  bf: {formula: "navy_bf_f(waist, hips, neck, person.height)", precision: 1, label: Body fat (Navy) points}
  d_bf: {formula: "bf - prev(bf)", precision: 1}
  arm_diff: {formula: "arm_r - arm_l", unit: cm}
  thigh_diff: {formula: "thigh_r - thigh_l", unit: cm}
primary: waist
rules:
  - id: first-sunday
    when: "is_nth_weekday(today(), 7, 1) and now() >= datetime(today(), clock('08:00'))"
    then: notify
    say: "Measure waist, hips, chest, neck, both arms and both thighs; front, side and back photos"
view: {chart: table, period: month}
---
