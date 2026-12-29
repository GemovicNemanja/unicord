---
unicord: 1
type: tracker
id: "53b4ff26-f8f8-4fd4-8b50-e94425bab16e"
name: skin-am
title: Morning skincare
value: {kind: choice, multiple: true, options: [cleanser, vitamin_c, moisturiser, spf]}
computed:
  spf_used: "if(value contains 'spf', 1, null)"
metrics:
  done_share: {level: day, formula: "share_of_options(value)"}
  spf_uses: {level: now, formula: "count_since(spf_used, date(last_entry(@skin-products, product == 'spf-50' and value == 'opened')))"}
  spf_left: {level: now, formula: "lookup(skincare, 'spf-50', 'size') - lookup(skincare, 'spf-50', 'per_use') * spf_uses", unit: mL}
  spf_runs_out: {level: now, formula: "add_days(today(), floor(spf_left / lookup(skincare, 'spf-50', 'per_use')))"}
primary: done_share
schedule: [{from: 2026-11-30, daily: true}]
rules:
  - {id: spf-low, when: "spf_left <= 7 * lookup(skincare, 'spf-50', 'per_use')", then: notify, say: "Sunscreen runs out about {spf_runs_out}"}
---
