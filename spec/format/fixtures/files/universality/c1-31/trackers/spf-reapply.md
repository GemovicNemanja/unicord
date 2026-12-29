---
unicord: 1
type: tracker
id: "ca730f5e-f444-4225-9f46-fc97a75aca98"
name: spf-reapply
title: Sunscreen reapplied
rules:
  - {id: reapply, when: "last(entries(@outdoors)[it.date == today()].value) == 'out' and since(@self) >= 2 h", then: notify, say: "Reapply sunscreen: {since(@self)} since the last", repeat: "2h"}
---
