---
unicord: 1
type: tracker
id: "b0f99557-7b7d-450a-acc6-f9ae4b9de32f"
name: energy
title: Energy
sensitivity: sensitive
value: {kind: scale, min: 1, max: 10, label: Energy}
define:
  "slot_of(c)": "if(between(c, clock('08:30'), clock('11:30')), 'morning', if(between(c, clock('12:30'), clock('15:30')), 'afternoon', if(between(c, clock('16:30'), clock('19:30')), 'evening', null)))"
  "slot_end(s)": "case(s, 'morning', clock('11:30'), 'afternoon', clock('15:30'), clock('19:30'))"
computed:
  slot: {formula: "slot_of(clock(entry.when))", label: Slot}
metrics:
  filled: {level: day, formula: "distinct(each(entries)[slot != null], slot)", label: Slots filled}
  dip: {level: day, formula: "mean(each(entries)[slot == 'morning'], value) - mean(each(entries)[slot == 'afternoon'], value)", label: Afternoon dip}
  completeness: {formula: "sum(filled) / (3 * (days_between(bucket_start(), today()) + 1))", unit: "%", label: Slots filled}
  morning_ok: {level: day, formula: "count(each(entries)[slot == 'morning']) > 0", label: Morning}
  afternoon_ok: {level: day, formula: "count(each(entries)[slot == 'afternoon']) > 0", label: Afternoon}
  evening_ok: {level: day, formula: "count(each(entries)[slot == 'evening']) > 0", label: Evening}
rules:
  - {id: slot-empty, for_each: {s: [morning, afternoon, evening]}, when: "clock(now()) >= slot_end(s) and count(each(entries)[it.date == today() and slot == s]) == 0", then: notify, say: "No {s} energy check-in yet"}
primary: value
view: {chart: line, period: week}
---
