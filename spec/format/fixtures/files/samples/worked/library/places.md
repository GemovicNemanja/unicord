---
unicord: 1
type: collection
id: "b542faa0-a053-4e37-bd3d-d74fbd93c18b"
name: places
title: Places
template: life/places@1
item_title: Place
fields:
  at: {kind: geo}
  country: {kind: link, to: countries}
  category: {kind: choice, options: [city, town, park, peak, venue, beach], open: true}
---
Places visited or to visit.
