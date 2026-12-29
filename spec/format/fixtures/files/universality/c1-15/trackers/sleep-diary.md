---
unicord: 1
type: tracker
id: "e6f025d4-9a9f-4474-b917-bf750c2b488a"
name: sleep-diary
title: Sleep diary
timing: session
sensitivity: sensitive
day: {attribute_to: end}
fields:
  lights: {kind: time, from_midday: true, required: true, label: Lights out}
  latency: {kind: duration, label: Time to fall asleep}
  wakeups: {kind: count, min: 0}
  waso: {kind: duration, label: Awake after sleep onset}
  wake: {kind: time, required: true, label: Final wake}
  quality: {kind: scale, min: 1, max: 5}
  nap: {kind: duration}
  flags: {kind: choice, multiple: true, options: [alcohol, caffeine]}
computed:
  tib: {formula: "entry.dur", display: {format: "h:mm"}, label: Time in bed}
  tst: {formula: "(wake - lights) - coalesce(latency, 0 min) - coalesce(waso, 0 min)", display: {format: "h:mm"}, label: Total sleep}
  efficiency: {formula: "tst / tib", unit: "%", precision: 1}
  seven_plus: "tst >= 7 h"
  late: "weekday(entry.date) <= 5 and lights > datetime(add_days(entry.date, -1), clock('23:30'))"
primary: tst
aggregate: {tst: mean, efficiency: mean}
metrics:
  lights_avg: {formula: "format('{0:h:mm}', quantity(mean(each(entries), minutes_of_day(it.lights) + if(hour(it.lights) < 12, 1440, 0)), 'min'))", label: Average lights out}
goals:
  seven: [{from: 2026-12-01, period: day, field: tst, at_least: "7 h"}]
---
