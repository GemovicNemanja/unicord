---
unicord: 1
type: tracker
id: "9fb0176e-e283-41b9-94f1-2a3c71432180"
name: posture
title: Posture
value: {kind: choice, options: [good, slouching, standing], required: true}
define:
  "prompt_at(d, i)": "datetime(d, clock('09:50')) + i * 1 h"
  "state_at(c, t)": "last(c[it.when <= t].value)"
metrics:
  good_share: {formula: "share(value in ['good', 'standing'])", unit: "%"}
  prompts: {level: day, formula: "if(weekday(bucket_end()) <= 5, count([0, 1, 2, 3, 4, 5, 6, 7][coalesce(state_at(entries(@desk)[it.date == bucket_end()], prompt_at(bucket_end(), it)), 'sitting') != 'away']), null)"}
  answered: {level: day, formula: "count(each(entries))"}
rules:
  - id: prompt
    when: "weekday(today()) <= 5 and count([0, 1, 2, 3, 4, 5, 6, 7][now() >= prompt_at(today(), it) and now() < prompt_at(today(), it) + 1 min]) > 0 and coalesce(state_at(entries(@desk)[it.date == today()], now()), 'sitting') != 'away'"
    then: notify
    say: "Sitting well, slouching or standing?"
actions:
  - {id: good, label: Good, value: good}
  - {id: slouch, label: Slouching, value: slouching}
  - {id: standing, label: Standing, value: standing}
---
