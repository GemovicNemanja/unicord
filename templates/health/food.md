---
unicord: 1
type: template
name: food
title: Food
summary: Calories, protein or both, each time you eat. A goal only if you want one.
version: 1
pack: health
of: tracker
params:
  track: {kind: choice, options: [calories, protein, both], labels: {calories: Calories, protein: Protein, both: Both}, default: calories, label: Count}
  meal: {kind: check, default: false, label: Meal, help: "Breakfast, lunch, dinner or snack on each entry."}
  carbs_fat: {kind: check, default: false, label: Carbs and fat, help: "Grams of each, next to the calories."}
  fibre: {kind: check, default: false, label: Fibre, help: "Grams a day, with its own total."}
  weekly_budget: {kind: check, default: false, label: A weekly budget, help: "Judge calories by the week instead of each day."}
  calorie_goal: {kind: quantity, unit: kcal, min: 1, required: false, label: Daily goal, help: "Optional. With no goal it just keeps count; at most or at least a number when you set one."}
  weekly_goal: {kind: quantity, unit: kcal, min: 1, required: false, label: Weekly budget, help: "Optional. Your calories for the whole week."}
  direction: {kind: choice, options: [at_most, at_least], labels: {at_most: at most, at_least: at least}, default: at_most, label: Toward it}
  protein_goal: {kind: quantity, unit: g, min: 1, required: false, label: Protein goal, help: "Optional. At least this much protein a day."}
  show_streak: {kind: check, default: false, label: Show a streak, help: "Forgiving: skips and pauses don’t break it. Off unless you turn it on."}
ask_if:
  weekly_budget: "{{track}} != protein"
  calorie_goal: "{{track}} != protein and !{{weekly_budget}}"
  weekly_goal: "{{weekly_budget}}"
  direction: "{{track}} != protein"
  protein_goal: "{{track}} != calories"
tracker:
  title: Food
  color: violet
  fields:
    calories: {kind: quantity, unit: kcal, label: Calories, only_if: "{{track}} != protein"}
    protein: {kind: quantity, unit: g, label: Protein, only_if: "{{track}} != calories"}
    food: {kind: text, label: What it was}
    meal: {kind: choice, options: [breakfast, lunch, dinner, snack], label: Meal, only_if: "{{meal}}"}
    carbs: {kind: quantity, unit: g, label: Carbs, only_if: "{{carbs_fat}}"}
    fat: {kind: quantity, unit: g, label: Fat, only_if: "{{carbs_fat}}"}
    fibre: {kind: quantity, unit: g, label: Fibre, only_if: "{{fibre}}"}
  polarity: neutral
  metrics:
    calories_a_day: {formula: "if(distinct_days(calories) > 0, sum(calories) / distinct_days(calories), null)", unit: kcal, precision: 0, label: Calories a day, only_if: "{{track}} != protein"}
    protein_a_day: {formula: "if(distinct_days(protein) > 0, sum(protein) / distinct_days(protein), null)", unit: g, precision: 0, label: Protein a day, only_if: "{{track}} != calories"}
  goals:
    calories:
      - {from: "{{created}}", period: day, field: calories, at_most: "{{calorie_goal}}", only_if: "{{calorie_goal}} and {{direction}} == at_most"}
      - {from: "{{created}}", period: day, field: calories, at_least: "{{calorie_goal}}", only_if: "{{calorie_goal}} and {{direction}} == at_least"}
    calories-week:
      - {from: "{{created}}", period: week, field: calories, at_most: "{{weekly_goal}}", only_if: "{{weekly_goal}} and {{direction}} == at_most"}
      - {from: "{{created}}", period: week, field: calories, at_least: "{{weekly_goal}}", only_if: "{{weekly_goal}} and {{direction}} == at_least"}
    protein: [{from: "{{created}}", period: day, field: protein, at_least: "{{protein_goal}}", only_if: "{{protein_goal}}"}]
  rules:
    - {id: needs-calories, "on": entry, when: "is_missing(calories)", then: refuse, say: Write the calories, only_if: "{{track}} == calories"}
    - {id: needs-protein, "on": entry, when: "is_missing(protein)", then: refuse, say: Write the protein, only_if: "{{track}} == protein"}
    - {id: needs-an-amount, "on": entry, when: "is_missing(calories) and is_missing(protein)", then: refuse, say: Write the calories or the protein, only_if: "{{track}} == both"}
  streak: {enabled: "{{show_streak}}", threshold: any, skip: pause, excused: pause, never_miss_twice: true}
  view: {chart: bars, period: week}
examples:
  - '- 12:40 calories=650 food="chicken salad"'
  - "- 16:10 calories=320"
  - '- 19:30 calories=540 protein=32 food="lentil soup" meal=dinner carbs=60 fat=18 fibre=9'
panels:
  - {chart: number, period: day, field: calories, show: ["n"], only_if: "{{track}} != protein"}
  - {chart: progress, period: day, field: calories, goal: calories, show: [remaining], only_if: "{{calorie_goal}}"}
  - {chart: progress, period: week, field: calories, goal: calories-week, show: [remaining], only_if: "{{weekly_goal}}"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: calories, only_if: "{{track}} != protein and !{{calorie_goal}}"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: calories, goal: calories, only_if: "{{calorie_goal}}"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, field: calories, show: [coverage], only_if: "{{track}} != protein and !{{calorie_goal}}"}
  - {chart: bars, period: {rolling: "30d"}, bucket: day, field: calories, goal: calories, show: [coverage], only_if: "{{calorie_goal}}"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: calories_a_day, only_if: "{{track}} != protein"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: calories, goal: calories-week, only_if: "{{weekly_goal}}"}
  - {chart: number, period: day, field: protein, only_if: "{{track}} != calories"}
  - {chart: progress, period: day, field: protein, goal: protein, show: [remaining], only_if: "{{protein_goal}}"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: protein, only_if: "{{track}} != calories and !{{protein_goal}}"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: protein, goal: protein, only_if: "{{protein_goal}}"}
  - {chart: bars, period: {rolling: "84d"}, bucket: week, field: protein_a_day, only_if: "{{track}} != calories"}
  - {chart: bars, period: {rolling: "7d"}, bucket: day, field: fibre, label: Fibre a day, only_if: "{{fibre}}"}
---
Each time you eat, write the calories, the protein or both, as you chose here, and what it was if you like, such as `calories=650 food="chicken salad"`. Your own numbers: nothing is looked up, so take them from the label or your own estimate and count the same way each time. A day without an entry stays empty and is never read as zero; a day you ate nothing can be written as `calories=0`. A goal is optional: without one, Food just keeps count and judges nothing. With one, say whether you want at most or at least that number a day; or turn on a weekly budget and give the calories for the whole week, to judge by the week instead of each day. In More options you can add the meal, carbs and fat, and fibre to each entry.
