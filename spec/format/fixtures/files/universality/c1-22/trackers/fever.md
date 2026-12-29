---
unicord: 1
type: tracker
id: "76d1ed85-63ff-46de-991e-1ca518762162"
name: fever
title: Temperature
sensitivity: sensitive
value: {kind: quantity, dimension: temperature, unit: degC, precision: 1}
fields:
  child: {kind: link, to: children, positional: true, required: true}
  method: {kind: choice, options: [ear, forehead, oral, armpit]}
partition_by: child
computed:
  temp_f: {formula: "convert(value, 'degF')", precision: 1, label: "°F"}
  fever_start: "value >= 38 degC and (is_missing(prev(value)) or prev(value) < 38 degC or entry.when - prev(entry.when) > 24 h)"
  started: "if(value < 38 degC, null, if(fever_start, entry.when, prev(entry.when, fever_start)))"
  doctor_at: {formula: "started + 72 h", label: Call the doctor if still feverish at}
rules:
  - {id: doctor, when: "last(value) >= 38 degC and now() >= last(doctor_at)", then: notify, urgent: true, say: "{child.title} has had a fever since {last(started)}: call the doctor"}
---
