---
unicord: 1
type: tracker
id: "ca897292-b5d9-4a05-9ee6-6b3d71d9cc7e"
name: coding
title: Coding
created: 2026-12-01
template: learning-and-work/coding@1
timing: session
fields:
  project: {kind: link, to: projects, positional: true}
  focus: {kind: choice, options: [deep, shallow, meeting, review]}
  commits: {kind: count}
aggregate: {dur: union_duration}
goals:
  deep-work: [{from: 2026-12-01, period: week, field: dur, where: "focus == 'deep'", at_least: "15h"}]
---
Coding sessions, often written by an agent.
