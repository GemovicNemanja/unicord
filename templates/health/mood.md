---
unicord: 1
type: template
name: mood
title: Mood
summary: How you feel from 1 to 5, as often as you like, with a note and tags.
icon: smile
version: 5
pack: health
of: tracker
params:
  name: {kind: text, max_length: 60, default: Mood, label: Name}
  word_1: {kind: text, max_length: 16, default: Awful, label: Word for 1, help: The lowest point of the scale.}
  word_2: {kind: text, max_length: 16, default: Bad, label: Word for 2}
  word_3: {kind: text, max_length: 16, default: Okay, label: Word for 3}
  word_4: {kind: text, max_length: 16, default: Good, label: Word for 4}
  word_5: {kind: text, max_length: 16, default: Great, label: Word for 5, help: The highest point of the scale.}
  polarity: {kind: choice, options: [build, limit, neutral], labels: {build: Higher is better, limit: Lower is better, neutral: Neither}, default: build, label: Which is better}
  starting_tags: {kind: list, of: {kind: choice, open: true}, default: "work,friends,family,exercise,outdoors,rest", label: Starting tags, help: "Tags to pick from, separated by commas. Add your own any time."}
  once_a_day: {kind: check, default: false, label: Once a day, help: One check-in a day; logging again replaces it.}
  name_feeling: {kind: check, default: false, label: Name the feeling, help: "Pick words like calm, tired or irritable. Add your own."}
  feeling_words: {kind: list, of: {kind: choice, open: true}, default: "calm,content,happy,tired,anxious,irritable,sad,stressed", label: Words, help: "The ones you pick from, separated by commas. You can type any other."}
  energy: {kind: check, default: false, label: Energy, help: "A second 1 to 5 rating for energy, charted beside mood."}
  late_day: {kind: check, default: false, label: "My day starts at 04:00", help: A check-in after midnight counts for the day before.}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Days in a row you checked in. Forgiving: skips and pauses don’t break it."}
ask_if:
  feeling_words: "{{name_feeling}}"
presets:
  energy:
    title: Energy
    summary: How much energy you have, from drained to high, with tags for what came before.
    icon: flame
    params: {name: Energy, word_1: Drained, word_2: Low, word_3: Okay, word_4: Good, word_5: High, starting_tags: "work,exercise,outdoors,rest,screens,travel"}
  stress:
    title: Stress
    summary: How stressed you feel, from none to overwhelmed, where lower is better.
    icon: contrast
    params: {name: Stress, word_1: None, word_2: A little, word_3: Some, word_4: A lot, word_5: Overwhelmed, polarity: limit, starting_tags: "work,money,family,health,commute,deadline"}
  anxiety:
    title: Anxiety
    summary: How anxious you feel, from calm to overwhelmed, where lower is better.
    icon: heart
    params: {name: Anxiety, word_1: Calm, word_2: Uneasy, word_3: Anxious, word_4: Very anxious, word_5: Overwhelmed, polarity: limit, starting_tags: "work,social,health,money,news,travel"}
  highs-and-lows:
    title: Highs and lows
    summary: Where your mood sits, from very low to very high, with level in the middle.
    icon: trendUp
    params: {name: Highs and lows, word_1: Very low, word_2: Low, word_3: Level, word_4: High, word_5: Very high, polarity: neutral, starting_tags: "sleep,work,friends,alone,exercise,travel"}
tracker:
  title: "{{name}}"
  icon: smile
  color: fuchsia
  value: {kind: scale, min: 1, max: 5, labels: ["{{word_1}}", "{{word_2}}", "{{word_3}}", "{{word_4}}", "{{word_5}}"]}
  fields:
    feelings: {kind: choice, multiple: true, options: "{{feeling_words}}", open: true, label: Feeling, only_if: "{{name_feeling}}"}
    energy: {kind: scale, min: 1, max: 5, labels: [drained, low, okay, good, high], label: Energy, only_if: "{{energy}}"}
  polarity: "{{polarity}}"
  aggregate: {value: {day: last, period: mean}, only_if: "{{once_a_day}}"}
  day: {rollover: "04:00", only_if: "{{late_day}}"}
  entry_tags: {open: true, groups: {tags: "{{starting_tags}}"}}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: awful, label: "{{word_1}}", value: 1}
    - {id: bad, label: "{{word_2}}", value: 2}
    - {id: okay, label: "{{word_3}}", value: 3}
    - {id: good, label: "{{word_4}}", value: 4}
    - {id: great, label: "{{word_5}}", value: 5}
  view: {chart: heatmap, period: year, tile: strip}
examples:
  - "- 09:30 4 #outdoors // slept well"
  - "- 21:00 2 energy=2 feelings=tired,irritable #work"
panels:
  - {chart: number, period: day, label: Today}
  - {chart: line, period: {rolling: "30d"}, bucket: day, trend: "sma:7", show: [coverage], label: Last 30 days}
  - {chart: heatmap, period: {rolling: "119d"}, bucket: day, label: Last 17 weeks}
  - {source: entries, period: year, group_by: {expr: "entry.tags"}, columns: [{id: mood, field: value, stat: mean, label: Average}, {id: days, field: value, stat: distinct_days, label: Days}], sort: "days desc", chart: table, label: On days with each tag}
  - {source: days, period: {rolling: "84d"}, group_by: {expr: "weekday(it.date)"}, columns: [{id: mood, field: value, stat: mean, label: Average}], chart: bars, label: By weekday}
  - {chart: line, period: {rolling: "30d"}, bucket: day, series: [value, energy], show: [coverage], label: Energy beside it, only_if: "{{energy}}"}
---
Tap how you feel, from 1 to 5, as often as you like; a day’s value is the mean of its taps, or with Once a day the last one, so logging again replaces it. The five words are your own: the template starts from awful, bad, okay, good and great, and its Energy, Stress, Anxiety and Highs and lows starting points use their own words, with lower better for stress and anxiety. Add a note after `//` or a tag for what the day held (`#work`, `#outdoors`), from the starting tags or your own. With Name the feeling, pick words for it (`feelings=tired,irritable`); with Energy, rate your energy from 1 to 5 as well (`energy=2`). The charts show today, the last 30 days, every day of the last 17 weeks, your average on days with each tag, and your average by weekday: side by side, never a cause.
