---
unicord: 1
type: tracker
id: "41be89ba-adee-4fc4-8cb9-8cff56e93143"
name: mood
title: Mood
sensitivity: sensitive
value: {kind: scale, min: 1, max: 5, labels: [awful, bad, meh, good, rad], colors: {awful: red, bad: orange, meh: gray, good: teal, rad: green}, direction: up}
fields:
  activities: {kind: choice, multiple: true, options: [work, exercise, friends, poor_sleep, conflict, cooking, sick, date, family], open: true}
define:
  "days_with(ds, t)": "ds[it.value != null and coalesce(it.activities contains t, false)]"
  "days_without(ds, t)": "ds[it.value != null and not coalesce(it.activities contains t, false)]"
computed:
  slot: "if(hour(entry.when) >= 6 and hour(entry.when) < 12, 'morning', if(hour(entry.when) >= 12 and hour(entry.when) < 18, 'afternoon', 'evening'))"
aggregate: {value: mean}
primary: value
metrics:
  with_ex: {formula: "mean(days_with(each(days), 'exercise').value)", precision: 2}
  without_ex: {formula: "mean(days_without(each(days), 'exercise').value)", precision: 2}
  n_with: "count(days_with(each(days), 'exercise'))"
  n_without: "count(days_without(each(days), 'exercise'))"
  exercise_note: "format('Exercise days {0} (n={1}) vs other days {2} (n={3}){4}', with_ex, n_with, without_ex, n_without, if(min(n_with, n_without) < 5, ' · small sample', ''))"
quick_log: [value, activities]
actions:
  - {id: rad, label: Rad, value: 5}
  - {id: good, label: Good, value: 4}
  - {id: meh, label: Meh, value: 3}
  - {id: bad, label: Bad, value: 2}
  - {id: awful, label: Awful, value: 1}
---
