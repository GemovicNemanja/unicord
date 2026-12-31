---
unicord: 1
type: template
name: thought-record
title: Thought record
summary: Write down a thought that upset you, then a more balanced one, and how strong the feeling was before and after.
icon: contrast
version: 1
pack: mind
of: tracker
params:
  name: {kind: text, max_length: 60, default: Thought record, label: Name}
  feelings: {kind: list, of: {kind: choice, open: true}, default: "anxious,sad,angry,ashamed,guilty,hurt", label: Feelings, help: "The ones offered when you write. You can type any other."}
  traps: {kind: check, default: false, label: Thinking traps, help: "Tick the patterns you notice, like all or nothing, catastrophising or mind reading. Charted by how often each comes up."}
  belief: {kind: check, default: false, label: How much you believed it, help: "0 to 100 for the thought, and again for the balanced one."}
  peak: {kind: check, default: false, label: Peak feeling, help: "How strong it got at its worst, for practice where you face something on purpose."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
tracker:
  title: "{{name}}"
  icon: contrast
  color: blue
  fields:
    situation: {kind: text, multiline: true, label: What happened}
    feeling: {kind: choice, options: "{{feelings}}", open: true, label: Feeling}
    before: {kind: scale, min: 0, max: 100, labels: {low: none, high: strongest}, label: How strong before}
    peak: {kind: scale, min: 0, max: 100, labels: {low: none, high: strongest}, label: How strong at its worst, only_if: "{{peak}}"}
    thought: {kind: text, multiline: true, label: The thought}
    belief: {kind: scale, min: 0, max: 100, labels: {low: not at all, high: completely}, label: How much I believed it, only_if: "{{belief}}"}
    traps: {kind: choice, multiple: true, options: [all_or_nothing, worst_case, mind_reading, fortune_telling, shoulds, labelling, ignoring_the_good, feelings_as_facts], open: true, label: Thinking traps, only_if: "{{traps}}"}
    balanced: {kind: text, multiline: true, label: A more balanced thought}
    balanced_belief: {kind: scale, min: 0, max: 100, labels: {low: not at all, high: completely}, label: How much I believe the balanced one, only_if: "{{belief}}"}
    after: {kind: scale, min: 0, max: 100, labels: {low: none, high: strongest}, label: How strong after}
  computed:
    record: {formula: "1", aggregate: sum, label: Records}
  primary: record
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  view: {chart: bars, period: week, tile: value}
examples:
  - '- 21:40 situation="No reply to my message" feeling=anxious before=80 thought="They’re annoyed with me" balanced="They’re busy; they often answer late" after=45'
  - '- 13:15 situation="Missed the deadline" feeling=sad before=70 peak=85 thought="I always let people down" belief=90 traps=all_or_nothing,labelling balanced="I was late once and said so early" balanced_belief=60 after=55'
panels:
  - {chart: number, period: week, stat: count, label: Records this week}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, stat: count, label: Records a week}
  - {source: entries, period: {rolling: "30d"}, columns: [{id: before, field: before, stat: mean, label: Before}, {id: after, field: after, stat: mean, label: After}, {id: records, field: before, stat: count, label: Records}], chart: bars, label: Feeling before and after}
  - {source: entries, period: {rolling: "30d"}, group_by: traps, columns: [{id: records, field: traps, stat: count, label: Records}], sort: "records desc", chart: bars, label: Thinking traps, only_if: "{{traps}}"}
---
One record when a thought upsets you: what happened, the feeling and how strong it is from 0 to 100, the thought, a more balanced one, and how strong the feeling is after. Only the numbers are charted: the records each week, and the average feeling before and after side by side, which says nothing about whether anything worked. The feeling at its worst, how much you believed each thought and the thinking traps you notice are optional, each once you turn it on.
