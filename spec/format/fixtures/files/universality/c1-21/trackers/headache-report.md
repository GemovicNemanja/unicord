---
unicord: 1
type: tracker
id: "2d20da78-6148-455f-8cc0-fe8153fdbca4"
name: headache-report
title: Medication-overuse check
log: false
sensitivity: sensitive
define:
  "each_month_at_least(m, cur, k)": "min(coalesce(pick(m, cur), 0), coalesce(pick(m, cur - 1), 0), coalesce(pick(m, cur - 2), 0), coalesce(pick(m, cur - 3), 0)) >= k"
metrics:
  triptan_days: "distinct_days(@acute-meds[all].is_triptan)"
  simple_days: "distinct_days(@acute-meds[all].is_simple)"
  acute_days: "distinct_days(@acute-meds[all].value)"
  triptan_months: {level: now, formula: "group(entries(@acute-meds[all])[med.class == 'triptan' and it.date >= start_of_month(add_months(today(), -3))], by: month_index(it.date), distinct(it.date))"}
  simple_months: {level: now, formula: "group(entries(@acute-meds[all])[med.class == 'simple_analgesic' and it.date >= start_of_month(add_months(today(), -3))], by: month_index(it.date), distinct(it.date))"}
rules:
  - {id: triptan-overuse, when: "each_month_at_least(triptan_months, month_index(today()), 10)", then: notify, say: "Triptans on 10 or more days in each of the last 4 months"}
  - {id: simple-overuse, when: "each_month_at_least(simple_months, month_index(today()), 15)", then: notify, say: "Simple painkillers on 15 or more days in each of the last 4 months"}
---
