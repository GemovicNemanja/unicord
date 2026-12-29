---
unicord: 1
type: tracker
id: "fe5775bd-df90-42c2-ae00-1976524214ac"
name: chain-lube
title: Chain lube
fields:
  bike: {kind: link, to: bikes, positional: true, required: true}
partition_by: bike
actions:
  - {id: lubed, label: Chain lubed, repeat: {last: true}}
---
