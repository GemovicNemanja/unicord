---
unicord: 1
type: collection
id: "c8435115-22ef-4a0d-be2d-a20e63e64e50"
name: plants
title: Plants
item_title: Plant
icon: leaf
template: home-and-things/plants@1
fields:
  species: {kind: text}
  room: {kind: choice, options: [living, bedroom, kitchen, office, balcony], open: true}
  water_every_days: {kind: count, min: 1, default: 7, label: Water every (days)}
  light: {kind: choice, options: [low, medium, bright, direct]}
  acquired: {kind: date}
---
Houseplants. water_every_days drives the watering tracker's schedule.
