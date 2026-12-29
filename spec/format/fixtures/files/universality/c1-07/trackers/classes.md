---
unicord: 1
type: tracker
id: "e1e6cefa-a891-4412-b91c-ac85c277d126"
name: classes
title: Classes
created: 2026-10-01
value: {kind: choice, options: [booked, attended, cancelled, late_cancelled, no_show], label: Status}
fields:
  class_type: {kind: choice, options: [spin, yoga, pilates, hiit], open: true}
  studio: {kind: link, to: studios, positional: true}
  pack: {kind: link, to: class-packs, default: pack-2026-10}
  cancelled_at: {kind: datetime}
week_start: mon
define:
  "of_pack(es, p)": "es[it.pack == p]"
computed:
  late: "value == 'late_cancelled' or (value == 'cancelled' and entry.when - cancelled_at < 12 h)"
  credit: "if(value == 'attended' or value == 'no_show' or late, 1, 0)"
  attended: "if(value == 'attended', 1, 0)"
  fee: {formula: "if(value == 'no_show', 15 USD, 0 USD)", unit: USD}
metrics:
  credits_left: {level: now, formula: "last(pack.credits) - sum(of_pack(each(entries), last(pack)).credit)"}
  cost_per_class: {level: now, formula: "(last(pack.price) + sum(of_pack(each(entries), last(pack)).fee)) / count(of_pack(each(entries), last(pack))[value == 'attended'])", unit: USD, precision: 2}
  days_to_expiry: {level: now, formula: "days_between(today(), last(pack.expires))"}
  in_time: {level: now, formula: "credits_left / (sum(credit, 28) / 28) <= days_to_expiry", label: Uses all credits before expiry}
primary: attended
goals:
  weekly: [{from: 2026-10-05, period: week, measure: entries, where: "value == 'attended'", at_least: 3}]
actions:
  - {id: attended, label: Attended, value: attended, repeat: {last: true, except: [cancelled_at]}}
---
