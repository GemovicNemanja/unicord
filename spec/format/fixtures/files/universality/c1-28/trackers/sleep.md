---
unicord: 1
type: tracker
id: "336d5d67-bf91-4581-8ba9-a50910e04b7b"
name: sleep
title: Sleep
sensitivity: sensitive
timing: session
day: {attribute_to: end}
computed:
  last_use: "last(entries(@screen-time)[it.when <= entry.start and it.when > entry.start - 12 h], it.when)"
  evening: "last(entries(@screen-time)[it.when <= entry.start and it.when > entry.start - 12 h], it.date)"
  prebed_gap: "entry.start - last_use"
  prebed_ok: "prebed_gap >= 1 h"
primary: dur
---
