---
unicord: 1
type: tracker
id: "0ec97efe-c405-48ab-aae7-debc947bb6ce"
name: screen-free
title: Screen-free time
timing: session
fields:
  activity: {kind: choice, options: [hike, reading, sport, friends, other], open: true}
aggregate: {dur: union_duration}
primary: dur
actions:
  - {id: start, label: Screen-free, start: true}
---
