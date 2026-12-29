---
unicord: 1
type: tracker
id: "b954a020-11a2-4bc2-89c4-97036c5c729d"
name: growth
title: Growth
created: 2026-12-01
template: body/growth@1
sensitivity: sensitive
fields:
  child: {kind: link, to: people, positional: true, required: true}
  height: {kind: quantity, dimension: length, unit: cm}
  weight: {kind: quantity, dimension: mass, unit: kg}
  head: {kind: quantity, dimension: length, unit: cm, label: Head circumference}
partition_by: child
stock_flow: stock
aggregate: {height: last, weight: last, head: last}
computed:
  bmi: {formula: "weight / height ^ 2", unit: kg/m^2, precision: 1}
primary: height
view: {chart: line, period: year}
---
Measurements of each child, at home or at a check-up.
