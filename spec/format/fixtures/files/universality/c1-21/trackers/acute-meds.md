---
unicord: 1
type: tracker
id: "72b52a08-926e-4bcb-be9a-26edb2dec205"
name: acute-meds
title: Acute medication
sensitivity: sensitive
value: {kind: quantity, dimension: mass, unit: mg, units_from: med}
fields:
  med: {kind: link, to: medications, positional: true, required: true}
  attack: {kind: link, to: "entry:migraine"}
day: {rollover: "00:00"}
computed:
  is_triptan: "if(med.class == 'triptan', 1, null)"
  is_simple: "if(med.class == 'simple_analgesic', 1, null)"
partition_by: med
metrics:
  next_allowed: {level: now, formula: "last_entry(@self) + med.repeat_after", label: Next allowed}
  mg_24h: {level: now, formula: "sum(value, within: 24 h)", unit: mg, label: Last 24 h}
rules:
  - {id: too-soon, "on": entry, when: "entry.when - prev(entry.when) < med.repeat_after", then: warn, say: "Only {entry.when - prev(entry.when)} since the last {med.title}; allowed from {prev(entry.when) + med.repeat_after}"}
  - {id: max-24h, "on": entry, when: "sum(value, within: 24 h) > med.max_24h", then: warn, say: "{sum(value, within: 24 h)} of {med.title} in 24 hours; the most is {med.max_24h}"}
---
