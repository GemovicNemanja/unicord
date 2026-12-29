---
unicord: 1
type: tracker
id: "1cd73af7-b8a9-4e91-882a-29e1285bc6b5"
name: medicine-b
title: Children's medicine-b
sensitivity: sensitive
value: {kind: quantity, dimension: volume, unit: mL}
fields:
  child: {kind: link, to: children, positional: true, required: true}
partition_by: child
computed:
  mg: {formula: "value * 100 mg / 5 mL", unit: mg}
  label_dose: "child.ibu_ml"
metrics:
  next_allowed: {level: now, formula: "last_entry(@self) + 6 h", label: Allowed from}
  doses_24h: {level: now, formula: "count(value, within: 24 h)", label: Doses in 24 h}
  mg_24h: {level: now, formula: "sum(mg, within: 24 h)", unit: mg}
  left_24h: {level: now, formula: "max(4 - doses_24h, 0)", label: More allowed}
  allowed_now: {level: now, formula: "coalesce(now() >= next_allowed, true) and doses_24h < 4", label: Allowed now}
rules:
  - {id: too-soon, "on": entry, when: "entry.when - prev(entry.when) < 6 h", then: warn, say: "Next dose for {child.title} is allowed from {prev(entry.when) + 6 h}"}
  - {id: cap, "on": entry, when: "count(value, within: 24 h) > 4", then: warn, say: "More than 4 doses in 24 hours for {child.title}"}
reminders: {ignore_quiet_hours: true}
actions:
  - {id: child-a, label: "Child A 7.5 mL", for: child-a, value: "7.5 mL"}
  - {id: child-b, label: "Child B 10 mL", for: child-b, value: "10 mL"}
---
