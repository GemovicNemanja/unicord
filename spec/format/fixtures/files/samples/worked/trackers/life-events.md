---
unicord: 1
type: tracker
id: "4e4adcde-0f2e-48bb-9d48-e878f0df7e8e"
name: life-events
title: Life events
created: 2026-12-01
template: life/life-events@1
value: {kind: choice, options: [illness, trip, injury, deload, holiday, life_event, note], open: true}
fields:
  until: {kind: date}
  scope: {kind: list, of: {kind: link, to: tracker}}
log_period: year
effects:
  kind: value
  until: until
  scope: scope
  map: {illness: [excuse, exclude], trip: [mark, excuse], injury: [segment, excuse], deload: [segment], holiday: [excuse]}
---
What happened that other trackers should know about.
