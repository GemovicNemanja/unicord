---
unicord: 1
type: tracker
id: "8df473ee-c4c6-4861-997a-09b40734bb15"
name: skin-products
title: Skincare products
value: {kind: choice, options: [opened, finished], required: true}
fields:
  product: {kind: link, to: skincare, positional: true, required: true}
partition_by: product
computed:
  expires: "if(value == 'opened', add_months(entry.date, product.pao_months), null)"
metrics:
  days_left: {level: day, formula: "if(asof(value, 3650) == 'finished', null, days_between(today(), asof(expires, 3650)))"}
  left_today: {level: now, period: day, formula: "days_left"}
goals:
  fresh: [{from: 2026-09-01, period: day, field: days_left, at_least: 8}]
rules:
  - {id: expiring, when: "left_today <= 7", then: notify, say: "{product.title} expires in {left_today} days"}
---
