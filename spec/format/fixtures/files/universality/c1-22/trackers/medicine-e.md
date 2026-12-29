---
unicord: 1
type: tracker
id: "12bd29b8-ff43-4919-86d2-7a8955a2792a"
name: medicine-e
title: Children's medicine-e
sensitivity: sensitive
value: {kind: quantity, dimension: volume, unit: mL}
fields:
  child: {kind: link, to: children, positional: true, required: true}
partition_by: child
computed:
  mg: {formula: "value * 160 mg / 5 mL", unit: mg}
  label_dose: "child.acet_ml"
metrics:
  next_allowed: {level: now, formula: "last_entry(@self) + 4 h", label: Allowed from}
  doses_24h: {level: now, formula: "count(value, within: 24 h)", label: Doses in 24 h}
  mg_24h: {level: now, formula: "sum(mg, within: 24 h)", unit: mg}
  left_24h: {level: now, formula: "max(5 - doses_24h, 0)", label: More allowed}
  allowed_now: {level: now, formula: "coalesce(now() >= next_allowed, true) and doses_24h < 5", label: Allowed now}
rules:
  - {id: too-soon, "on": entry, when: "entry.when - prev(entry.when) < 4 h", then: warn, say: "Next dose for {child.title} is allowed from {prev(entry.when) + 4 h}"}
  - {id: cap, "on": entry, when: "count(value, within: 24 h) > 5", then: warn, say: "More than 5 doses in 24 hours for {child.title}"}
reminders: {ignore_quiet_hours: true}
actions:
  - {id: child-a, label: "Child A 7.5 mL", for: child-a, value: "7.5 mL"}
  - {id: child-b, label: "Child B 10 mL", for: child-b, value: "10 mL"}
---
