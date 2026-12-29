---
unicord: 1
type: tracker
id: "2c711ae5-ced7-414e-ab47-8072944c15e4"
name: medication
title: Medication
sensitivity: sensitive
value: {kind: quantity, dimension: [mass, count], unit: mg, units_from: med}
fields:
  med: {kind: link, to: medications, positional: true, required: true}
partition_by: med
schedule:
  - {from: 2026-12-14, for: medicine-a, daily: true, at: ["06:30"], window_minutes: 60}
  - {from: 2026-12-14, for: vitamin-d3, daily: true, at: ["07:15"], window_minutes: 60}
  - {from: 2026-12-14, for: vitamin-b12, weekdays: [mon], at: ["07:15"], window_minutes: 60}
  - {from: 2026-12-14, for: calcium, daily: true, at: ["11:00"], window_minutes: 60}
  - {from: 2026-12-14, for: medicine-c, daily: true, at: ["21:00"], window_minutes: 60}
computed:
  after_at: "last(entries(@self[all])[med == entry.med.after and it.when < entry.when], it.when)"
  earliest: "after_at + med.gap"
  delay: {formula: "if(slot_state(@self, entry.date, 1) == 'late', entry.when - slot_time(@self, entry.date, 1), null)", display: {format: "h:mm"}, label: Late by}
metrics:
  left: {level: now, formula: "asof(@pill-count, 365) - count_since(value, last_entry(@pill-count))", label: Pills left}
  days_left: {level: now, formula: "left / med.per_day * 1 d", unit: d}
  sched: {formula: "count(dates(bucket_start(), today())[is_due(@self, it)])", rollup: sum}
  taken: {formula: "count(dates(bucket_start(), today())[slot_state(@self, it, 1) in ['onTime', 'early', 'late']])", rollup: sum}
  on_time: {formula: "count(dates(bucket_start(), today())[slot_state(@self, it, 1) == 'onTime'])", rollup: sum}
  adherence: {formula: "taken / sched", unit: "%"}
  on_time_rate: {formula: "on_time / sched", unit: "%"}
rules:
  - {id: spacing, "on": entry, when: "entry.when < earliest", then: warn, say: "{med.title} at {clock(entry.when)}: earliest {clock(earliest)}, {med.gap} after {med.after.title}"}
  - {id: refill, when: "days_left <= 7 d", then: notify, say: "{med.title}: about {days_left} left, time to refill"}
actions:
  - {id: morning, label: Morning, entries: [{for: vitamin-d3, value: "2000 IU"}]}
  - {id: monday-morning, label: Monday morning, entries: [{for: vitamin-d3, value: "2000 IU"}, {for: vitamin-b12, value: "1000 ug"}]}
reminders: {ignore_quiet_hours: true}
---
