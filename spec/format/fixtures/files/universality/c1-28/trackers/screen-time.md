---
unicord: 1
type: tracker
id: "50d3d073-4503-486c-a206-c8b30aba8650"
name: screen-time
title: Screen time
fields:
  social: {kind: duration}
  entertainment: {kind: duration}
  productivity: {kind: duration}
  pickups: {kind: count}
computed:
  total: "coalesce(social, 0 min) + coalesce(entertainment, 0 min) + coalesce(productivity, 0 min)"
primary: total
polarity: limit
day: {empty: missing}
cardinality: {max: 1, per: day}
goals:
  social-cap: [{from: 2026-12-07, period: day, field: social, at_most: "60m"}]
---
