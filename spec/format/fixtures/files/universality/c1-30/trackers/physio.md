---
unicord: 1
type: tracker
id: "57fda3bd-6d68-4532-b159-b4de094b50a3"
name: physio
title: Physio exercises
timing: session
sensitivity: sensitive
fields:
  pain_before: {kind: scale, min: 0, max: 10, labels: {low: no pain, high: worst imaginable}}
  pain_after: {kind: scale, min: 0, max: 10, labels: {low: no pain, high: worst imaginable}}
children:
  exercises:
    fields:
      ex: {kind: link, to: hep, required: true}
    computed:
      done_sets: "count(sets[complete])"
    children:
      sets:
        fields:
          reps: {kind: count, min: 0}
          hold: {kind: duration, unit_keys: true}
        computed:
          complete: "if(is_missing(parent.ex.hold), reps >= parent.ex.reps, hold >= if(is_missing(parent.ex.step), parent.ex.hold, entry.ws_target))"
define:
  "planned_sets(c, d, g)": "sum(c[it.group == g and case(weekday(d), 1, 'mon', 2, 'tue', 3, 'wed', 4, 'thu', 5, 'fri', 6, 'sat', 'sun') in it.days].sets)"
computed:
  flare: "pain_after - pain_before >= 3 or pain_after >= 6"
  has_ws: "count(exercises[ex == 'wall-sit']) > 0"
  ws_target: {formula: "coalesce(prev(ws_next, has_ws), lookup(hep, 'wall-sit', 'hold'))", unit: s}
  ws_ok: "has_ws and not flare and pain_after <= 2 and all(exercises[ex == 'wall-sit'].sets, complete) and count(exercises[ex == 'wall-sit'].sets) >= lookup(hep, 'wall-sit', 'sets')"
  ws_run: "if(ws_ok, mod(coalesce(prev(ws_run, has_ws), 0), 3) + 1, 0)"
  ws_next: {formula: "if(ws_run == 3, ws_target + lookup(hep, 'wall-sit', 'step'), ws_target)", unit: s, aggregate: last}
  ws_left: {formula: "if(has_ws, 3 - ws_run, null)", aggregate: last}
  str_done: {formula: "sum(exercises[ex.group == 'strengthen'].done_sets)", aggregate: sum}
  str_planned: {formula: "sum(exercises[ex.group == 'strengthen'], ex.sets)", aggregate: sum}
  str_share: {formula: "str_done / str_planned", unit: "%"}
  stretched: "count(exercises[ex.group == 'stretch' and all(sets, complete)]) >= 2"
metrics:
  planned_week: {formula: "sum(dates(bucket_start(), bucket_end()), planned_sets(items(hep), it, 'strengthen'))"}
  stretch_planned: {formula: "count(dates(bucket_start(), bucket_end())[planned_sets(items(hep), it, 'stretch') > 0])"}
  plan_today: {level: now, formula: "group(items(hep)[weekday_name(today()) in it.days], by: it.slug, sum(sets))"}
  done_today: {level: now, period: day, formula: "group(each(exercises), by: ex, sum(done_sets))"}
  next_step_from: {level: now, formula: "if(last(ws_left) == 0, first(dates(add_days(today(), 1), add_days(today(), 28))[weekday_name(it) in lookup(hep, 'wall-sit', 'days')]), first(slice(dates(add_days(today(), 1), add_days(today(), 28))[weekday_name(it) in lookup(hep, 'wall-sit', 'days')], last(ws_left), last(ws_left))))"}
schedule: [{from: 2026-12-07, daily: true}]
goals:
  strength-sets: [{from: 2026-12-07, period: week, field: str_done, at_least: "= planned_week"}]
  stretch-days: [{from: 2026-12-07, period: week, measure: days, where: "stretched", at_least: "= stretch_planned"}]
  no-flare: [{from: 2026-12-07, period: day, measure: entries, where: "flare", at_most: 0}]
---
