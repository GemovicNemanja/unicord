---
unicord: 1
type: template
name: quit-or-cut-down
title: Quit or cut down
summary: Days free since you started, with slips logged honestly and earlier runs kept, to quit or to stay under a limit.
icon: minusCircle
version: 6
pack: habits
of: tracker
params:
  what: {kind: text, max_length: 60, label: What you are quitting}
  started: {kind: date, default: "{{today}}", label: Started on, help: The day you stopped. The count of days starts here.}
  cut_down: {kind: check, default: false, label: Cut down instead, help: Set a daily or weekly limit instead of none at all.}
  limit: {kind: count, min: 1, default: 1, label: Most}
  limit_period: {kind: choice, options: [day, week], labels: {day: A day, week: A week}, default: day, label: Per}
  money: {kind: check, default: false, label: Money kept, help: "What you’d spend on a usual day; shows the total since you started, slips and all."}
  cost_per_day: {kind: quantity, dimension: currency, min: 0, required: false, label: Cost a day, help: "Such as 8 EUR."}
  cravings: {kind: check, default: false, label: Cravings, help: "Log a craving and how strong it was, even when you don’t slip."}
  slip_resets: {kind: check, default: false, label: A slip resets the count, help: "Off: a slip starts a new run and earlier free days stay counted. On: the total starts again from 0."}
  show_streak: {kind: check, default: true, label: Show a streak, help: "Days in a row free, with your longest run beside it."}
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
    free_day: {level: day, formula: "value == 0", label: A free day}
    slip_day: {level: day, formula: "value > 0", label: A day with a slip}
    days_counted: {level: now, formula: "days_between(date('{{started}}'), today())", label: Days since you started, only_if: "!{{slip_resets}}"}
    free_days: {level: now, formula: "days_between(date('{{started}}'), today()) - count_since(slip_day, date('{{started}}')) + count_since(slip_day, today())", label: Free days since you started}
    days_free: {level: now, formula: "coalesce(days_since(value > 0), days_between(date('{{started}}'), today()))", label: Days since the last slip}
    free_for: {level: now, formula: "if(days_free < 3, coalesce(since(value > 0), days_free * 1 d + hour(now()) * 1 h + minute(now()) * 1 min), days_free * 1 d)", label: Free for, help: "To the hour over the first 3 days, then in days."}
    next_milestone: {level: now, formula: "if(days_free < 1, 1, if(days_free < 3, 3, if(days_free < 7, 7, if(days_free < 14, 14, if(days_free < 30, 30, if(days_free < 60, 60, if(days_free < 90, 90, if(days_free < 180, 180, if(days_free < 365, 365, (floor(days_free / 365) + 1) * 365)))))))))", label: Next milestone, help: "In days free: 1, 3, 7, 14, 30, 60, 90, 180 and 365, then each year."}
    days_to_go: {level: now, formula: "next_milestone - days_free", label: Days to the next milestone}
    money_kept: {level: now, formula: "free_days * {{cost_per_day}}", precision: 2, label: Money kept since you started, only_if: "{{cost_per_day}}"}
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
  - {chart: number, period: day, field: free_for}
  - {chart: number, period: lifetime, stat: streak, show: [best], only_if: "{{show_streak}}"}
  - {chart: number, period: day, field: free_days, only_if: "!{{slip_resets}}"}
  - {chart: number, period: day, field: money_kept, only_if: "{{cost_per_day}}"}
  - {chart: number, period: day, field: next_milestone}
  - {chart: number, period: day, field: days_to_go}
  - {source: days, period: month, columns: [{id: free, field: free_day, stat: count, label: Free days}], chart: bars, label: Free days this month}
  - {source: days, period: year, columns: [{id: free, field: free_day, stat: count, label: Free days}], chart: bars, label: Free days this year}
  - {chart: heatmap, period: year, bucket: day, goal: limit}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, goal: limit, only_if: "{{cut_down}} and {{limit_period}} != week"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, goal: limit, only_if: "{{cut_down}} and {{limit_period}} == week"}
---
Tap Slipped each time, or write how many; a day without a slip counts as a free day. The count starts on the day you stopped, the goal's `from`; change it there if you need to. A slip starts a new run: the days since the last slip count up again, shown to the hour over the first 3 days, with the next milestone (1, 3, 7, 14, 30, 60, 90, 180 and 365 days, then each year) and the days to go. Unless a slip resets the count, the free days since you started stay counted, slips left out; this month's and this year's free days are shown against the days so far, such as 28 of 30. To cut down, set the most in a day or a week instead of none at all. With cravings on, tap Craving to note one you resisted, with a trigger if it helps. With a cost a day, the money you kept is the free days since you started times that cost, and a slip never takes it back. One slip after a free day does not reset the streak, and your best run is always kept.
