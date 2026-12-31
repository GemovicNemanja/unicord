---
unicord: 1
type: template
name: quit-or-cut-down
title: Quit or cut down
summary: Days since you last slipped, with your best run kept, to quit or to stay under a limit.
icon: minusCircle
version: 5
pack: habits
of: tracker
params:
  what: {kind: text, max_length: 60, label: What you are quitting}
  started: {kind: date, default: "{{today}}", label: Started on, help: The day you stopped. The count of days starts here.}
  cut_down: {kind: check, default: false, label: Cut down instead, help: Set a daily or weekly limit instead of none at all.}
  limit: {kind: count, min: 1, default: 1, label: Most}
  limit_period: {kind: choice, options: [day, week], labels: {day: A day, week: A week}, default: day, label: Per}
  money: {kind: check, default: false, label: Money saved, help: "Enter what it cost a day, and see what you’ve kept."}
  cost_per_day: {kind: quantity, dimension: currency, min: 0, required: false, label: Cost a day, help: "Such as 8 EUR."}
  cravings: {kind: check, default: false, label: Cravings, help: "Log a craving and how strong it was, without counting it as a slip."}
  slip_resets: {kind: check, default: false, label: A slip resets the count, help: "Off: the count keeps going and the slip is noted."}
  show_streak: {kind: check, default: true, label: Show a streak, help: "On here. Your best run and earlier runs are kept, even after a slip."}
ask_if:
  limit: "{{cut_down}}"
  limit_period: "{{cut_down}}"
  cost_per_day: "{{money}}"
tracker:
  title: "{{what}}"
  icon: minusCircle
  color: fuchsia
  value: {kind: count}
  fields:
    craving: {kind: scale, min: 1, max: 5, label: Craving, only_if: "{{cravings}}"}
    trigger: {kind: choice, options: [stress, boredom, social, routine, after_meal, alcohol], open: true, label: Trigger}
  polarity: limit
  day: {empty: zero}
  metrics:
    days_counted: {level: now, formula: "days_between(date('{{started}}'), today())", label: Days since you started, only_if: "!{{slip_resets}}"}
    days_free: {level: now, formula: "days_since(value > 0)", label: Days since the last slip}
    money_kept: {level: now, formula: "days_free * {{cost_per_day}}", label: Money kept since the last slip, only_if: "{{cost_per_day}}"}
  goals:
    limit:
      - {from: "{{started}}", period: day, at_most: 0, only_if: "!{{cut_down}}"}
      - {from: "{{started}}", period: "{{limit_period}}", at_most: "{{limit}}", only_if: "{{cut_down}}"}
  streak: {enabled: "{{show_streak}}", threshold: "goal:limit", skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: slip, label: Slipped, value: 1}
    - {id: craving, label: Craving, value: 0, fields: {craving: 3}, only_if: "{{cravings}}"}
  view: {chart: heatmap, period: year, tile: streak}
examples:
  - "- 10:40 1 trigger=stress"
  - "- 21:15 0 trigger=social // said no"
panels:
  - {chart: number, period: day, field: days_counted, only_if: "!{{slip_resets}}"}
  - {chart: number, period: day, field: days_free}
  - {chart: number, period: day, field: money_kept, only_if: "{{cost_per_day}}"}
  - {chart: number, period: lifetime, stat: streak, show: [best], only_if: "{{show_streak}}"}
  - {chart: heatmap, period: year, bucket: day, goal: limit}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, goal: limit, only_if: "{{limit_period}} != week"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, goal: limit, only_if: "{{limit_period}} == week"}
---
Tap Slipped each time, or write how many; a day without a slip counts as a free day. The count starts on the day you stopped, the goal's `from`; change it there if you need to. Unless a slip resets the count, the count of days keeps going from that day and each slip is noted beside it; either way the days since the last slip are shown too. To cut down, set the most in a day or a week instead of none at all. With cravings on, tap Craving to note one you resisted, with a trigger if it helps. With a cost a day, the money you kept is the days since the last slip times that cost. One slip after a free day does not reset the streak, and your best run is always kept.
