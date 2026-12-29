---
unicord: 1
type: tracker
id: "30e86f73-b726-41a7-8285-f65d863327f5"
name: rounds
title: Rounds
created: 2022-10-01
timing: session
fields:
  effort: {kind: scale, min: 1, max: 10}
children:
  blocks:
    fields:
      label: {kind: choice, options: [one, two, three, four], required: true}
    children:
      sets:
        fields:
          size: {kind: quantity, dimension: mass, unit: kg, unit_keys: true}
          times: {kind: count, min: 1, required: true}
        children:
          parts:
            fields:
              side: {kind: choice, options: $sides}
              hold: {kind: duration}
        computed:
          load: "size * times"
          half_load: "half(load)"
    computed:
      total: "sum(sets.load)"
computed:
  volume: "sum(blocks.total)"
primary: volume
aggregate: {blocks.sets.size: max}
records:
  - {of: blocks.sets.size, best: max, group_by: blocks.label}
---
Sessions of blocks, sets and parts: rows three levels deep.
