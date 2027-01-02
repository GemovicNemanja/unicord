---
unicord: 1
type: template
name: symptoms
title: Symptoms
summary: Rate the symptoms you choose from 0 to 10, and see how often each comes.
icon: bandage
version: 5
pack: body
of: tracker
params:
  name: {kind: text, max_length: 60, default: Symptoms, label: Name}
  symptoms: {kind: list, of: {kind: choice, open: true}, default: "headache,back_pain", label: Your symptoms, help: "The ones you want to rate, separated by commas. Add more any time."}
  words: {kind: check, default: false, label: "Mild, moderate, severe", help: Three words instead of 0 to 10.}
  location: {kind: check, default: false, label: Where in the body, help: "Pick areas, with left, right or both."}
  feels: {kind: check, default: false, label: What it feels like, help: "Words like dull, sharp or throbbing. Add your own."}
  feel_options: {kind: list, of: {kind: choice, open: true}, default: "dull,sharp,throbbing,burning,aching,tingling,itchy", label: Words, help: "The ones you want to pick from, separated by commas. Add more any time."}
  how_long: {kind: check, default: false, label: How long it lasted, help: Minutes or hours for each episode.}
  triggers: {kind: check, default: false, label: Possible triggers, help: "Tick what came before, such as poor sleep, a meal or stress. Shown side by side, never as a cause."}
  trigger_options: {kind: list, of: {kind: choice, open: true}, default: "stress,poor_sleep,food,alcohol,weather,screens,exercise", label: Triggers, help: "The ones you want to pick from, separated by commas. Add more any time."}
  treatments: {kind: check, default: false, label: Treatments and whether they helped, help: "What you took or did, then later whether you felt it helped."}
  treatment_options: {kind: list, of: {kind: choice, open: true}, default: "rest,pain_reliever,heat,cold,stretching", label: Treatments, help: "The ones you want to pick from, separated by commas. Add more any time."}
  crash_days: {kind: check, default: false, label: Crash days, help: "Mark a day you had to stop and rest, counted each month."}
  energy: {kind: check, default: false, label: Energy today, help: A 0 to 10 energy rating once a day.}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Days in a row you logged, “None today” included. Forgiving: skips and pauses don’t break it."}
ask_if:
  feel_options: "{{feels}}"
  trigger_options: "{{triggers}}"
  treatment_options: "{{treatments}}"
  show_streak: "!{{words}}"
presets:
  pain:
    title: Pain
    summary: Aches and pains, where they are, what they feel like and how long they last.
    params: {name: Pain, symptoms: "back_pain,neck_pain,joint_pain,headache", location: true, feels: true, how_long: true, treatments: true}
  allergies:
    title: Allergies
    summary: Sneezing, itchy eyes and more, beside what came before them.
    params: {name: Allergies, symptoms: "sneezing,runny_nose,itchy_eyes,blocked_nose,rash", triggers: true, trigger_options: "pollen,dust,pets,food,mould", treatments: true}
  menopause:
    title: Menopause
    summary: Hot flushes, sleep and mood, with your energy each day.
    params: {name: Menopause, symptoms: "hot_flushes,night_sweats,poor_sleep,low_mood,brain_fog,joint_pain", triggers: true, trigger_options: "alcohol,caffeine,stress,spicy_food,heat", energy: true}
  long-covid:
    title: Long COVID and fatigue
    summary: Fatigue and what comes with it, your energy each day and the days you had to stop and rest.
    params: {name: Long COVID and fatigue, symptoms: "fatigue,brain_fog,breathlessness,muscle_aches,headache", triggers: true, trigger_options: "exertion,poor_sleep,stress,heat", crash_days: true, energy: true}
  skin:
    title: Skin
    summary: Itch, rash and flare-ups, where they are and what came before them.
    params: {name: Skin, symptoms: "itch,rash,dryness,redness", location: true, triggers: true, trigger_options: "soap,heat,sweat,stress,food,weather", treatments: true, treatment_options: "moisturiser,cream,cool_compress"}
  premenstrual:
    title: Premenstrual symptoms
    summary: Cramps, bloating, mood and energy in the days before a period.
    params: {name: Premenstrual symptoms, symptoms: "cramps,bloating,breast_tenderness,headache,low_mood,irritability", energy: true}
tracker:
  title: "{{name}}"
  icon: bandage
  color: teal
  sensitivity: sensitive
  value: {kind: scale, min: 0, max: 10, labels: {low: none, high: worst}, only_if: "!{{words}}"}
  fields:
    symptom: {kind: choice, options: "{{symptoms}}", open: true, label: Symptom}
    severity: {kind: scale, min: 0, max: 3, labels: [none, mild, moderate, severe], label: How bad, only_if: "{{words}}"}
    location: {kind: choice, multiple: true, options: [head, face, neck, shoulders, chest, upper_back, lower_back, stomach, arms, hands, hips, legs, feet, joints, skin], open: true, label: Where, only_if: "{{location}}"}
    side: {kind: choice, options: [left, right, both], label: Side, only_if: "{{location}}"}
    feels: {kind: choice, multiple: true, options: "{{feel_options}}", open: true, label: Feels like, only_if: "{{feels}}"}
    lasted: {kind: duration, label: How long it lasted, only_if: "{{how_long}}"}
    triggers: {kind: choice, multiple: true, options: "{{trigger_options}}", open: true, label: Possible triggers, only_if: "{{triggers}}"}
    treatment: {kind: choice, multiple: true, options: "{{treatment_options}}", open: true, label: Treatment, only_if: "{{treatments}}"}
    helped: {kind: check, label: It helped, only_if: "{{treatments}}"}
    crash: {kind: check, default: false, label: Crash day, only_if: "{{crash_days}}"}
    energy: {kind: scale, min: 0, max: 10, labels: {low: none, high: full}, label: Energy today, only_if: "{{energy}}"}
  partition_by: symptom
  aggregate: max
  streak: {enabled: "{{show_streak}}", threshold: "= value >= 0", skip: pause, excused: pause, never_miss_twice: true}
  actions:
    - {id: none-today, label: None today, value: 0, only_if: "!{{words}}"}
    - {id: none-today, label: None today, fields: {severity: 0}, only_if: "{{words}}"}
  quick_log: [symptom]
  view: {chart: line, period: month, tile: value}
examples:
  - "- 15:00 6 symptom=headache location=head side=both feels=throbbing lasted=2h triggers=poor_sleep"
  - "- 21:30 3 symptom=headache treatment=pain_reliever helped=true"
  - "- 10:00 4 symptom=back_pain location=lower_back side=left feels=dull crash=true energy=3"
  - "- 21:00 0"
panels:
  - {chart: number, period: day, where: "symptom", label: Today}
  - {chart: bars, period: month, window: 3, bucket: month, stat: distinct_days, where: "value > 0", label: Days with each symptom, only_if: "!{{words}}"}
  - {chart: bars, period: month, window: 3, bucket: month, stat: distinct_days, where: "severity > 0", label: Days with each symptom, only_if: "{{words}}"}
  - {chart: line, period: {rolling: "30d"}, bucket: day, where: "symptom", trend: "sma:7", show: [coverage]}
  - {chart: bars, period: month, window: 6, bucket: month, field: crash, stat: distinct_days, where: "crash", group_by: none, label: Crash days a month, only_if: "{{crash_days}}"}
  - {chart: line, period: {rolling: "30d"}, bucket: day, field: energy, group_by: none, show: [coverage], label: Energy, only_if: "{{energy}}"}
---
One line when a symptom comes or changes: the symptom and how bad it is from 0 (none) to 10 (worst), such as `6 symptom=headache`. Name your own symptoms, such as `symptom=tinnitus`, and write each the same way every time, since each name is tracked on its own. With Mild, moderate, severe on, rate it in three words instead: `severity=1` is mild, `2` moderate and `3` severe. On a day without any, None today writes `0` with no symptom, so the day counts as logged; a day without a line is unknown, never symptom-free. Where it is and on which side, what it feels like, how long it lasted, what may have set it off, what you took or did and whether it helped, a crash day you had to stop and rest, and your energy from 0 to 10 are optional, each once you turn it on. Triggers are shown beside your ratings, never as a cause, and nothing here says what a symptom means.
