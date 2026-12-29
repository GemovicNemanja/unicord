---
unicord: 1
type: tracker
id: "a5b0f953-5cce-4053-adef-82a4ace365e6"
name: rides
title: Rides
fields:
  bike: {kind: link, to: bikes, positional: true, required: true}
  env: {kind: choice, options: [indoor, outdoor], required: true, label: Indoor or outdoor}
  dist: {kind: quantity, dimension: length, unit: km, min: 0}
  elev: {kind: quantity, dimension: length, unit: m, min: 0, label: Elevation gain}
  np: {kind: quantity, unit: W, min: 0, label: Normalized power}
  avg_hr: {kind: quantity, unit: bpm}
partition_by: bike
define:
  "coggan_tss(sec, np, ftp)": "sec * np * (np / ftp) / (ftp * 3600) * 100"
computed:
  ftp: {formula: "asof(@ftp, 3650)", unit: W, label: FTP used}
  ifactor: {formula: "np / ftp", precision: 2, label: IF}
  tss: {formula: "coggan_tss(number(entry.dur, 's'), np, ftp)", precision: 1, label: TSS}
  outdoor_km: {formula: "if(env == 'outdoor', coalesce(dist, 0 km), 0 km)", unit: km}
aggregate: {tss: sum, outdoor_km: sum, dist: sum}
primary: tss
metrics:
  weekly_tss: {formula: "sum(tss)", precision: 1}
  km_since_lube: {level: now, formula: "sum_since(outdoor_km, last_entry(@chain-lube))", unit: km, precision: 1}
rules:
  - {id: lube, when: "km_since_lube >= 300 km", then: notify, say: "Lube the chain on {bike.title}: {km_since_lube} outdoors since the last lube"}
records:
  - {of: tss, best: max, level: entry}
  - {of: tss, best: max, level: week}
---
