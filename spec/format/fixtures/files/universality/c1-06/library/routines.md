---
unicord: 1
type: collection
id: "7e46cc50-9dcd-4aef-aa35-be2de8b9c21a"
name: routines
fields:
  rounds: {kind: count, min: 1}
  work: {kind: duration}
  rest: {kind: duration}
  moves: {kind: list, of: {kind: text}}
computed:
  move_count: "len(moves)"
---
