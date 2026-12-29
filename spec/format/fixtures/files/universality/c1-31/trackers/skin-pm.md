---
unicord: 1
type: tracker
id: "32b233e0-f9ad-48b0-9c3c-48c70f66b611"
name: skin-pm
title: Evening skincare
value: {kind: choice, multiple: true, options: [cleanser, moisturiser]}
fields:
  irritation: {kind: scale, min: 0, max: 5}
metrics:
  done_share: {level: day, formula: "share_of_options(value)"}
  irr_high: {level: day, formula: "max(irritation) >= 3"}
  irr_twice: {level: day, formula: "irr_high and lag(irr_high, 1)"}
primary: done_share
schedule: [{from: 2026-11-30, daily: true}]
---
