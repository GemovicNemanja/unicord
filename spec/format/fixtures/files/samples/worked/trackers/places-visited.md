---
unicord: 1
type: tracker
id: "732ab7c9-b1d9-4628-9b35-1d4ddf4b2e04"
name: places-visited
title: Places visited
created: 2026-12-01
template: life/places-visited@1
fields:
  place: {kind: link, to: places, positional: true, required: true}
  with: {kind: list, of: {kind: link, to: people}}
  at: {kind: geo}
aggregate: {place.country: distinct_ever}
goals:
  countries-50: [{from: 2020-01-01, period: lifetime, measure: distinct, field: place.country, universe: countries, at_least: 50}]
---
Every visit to a place, with whom.
