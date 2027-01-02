import Foundation
import Testing
import UnicordStore

@testable import UnicordService

/// Params asked only when an earlier one says so, presets, and the options of the built-ins that
/// use them (`spec/format/template.md`, Asked only when and Presets).
@Suite struct TemplatePresetTests {
  func builtIn(_ folders: Folders) throws -> FolderLibrary {
    try TemplateUseTests().library(folders)
  }

  @Test func readsAConditionOfEachForm() {
    let values = ["on": "true", "off": "false", "kind": "weekdays"]
    #expect(TemplateCondition("{{on}}")?.holds(values) == true)
    #expect(TemplateCondition("{{off}}")?.holds(values) == false)
    #expect(TemplateCondition("{{empty}}")?.holds(values) == false)
    #expect(TemplateCondition("!{{off}}")?.holds(values) == true)
    #expect(TemplateCondition("!{{empty}}")?.holds(values) == true)
    #expect(TemplateCondition("{{kind}} == weekdays")?.holds(values) == true)
    #expect(TemplateCondition("{{kind}} != weekdays")?.holds(values) == false)
    #expect(TemplateCondition("{{empty}} != weekdays")?.holds(values) == true)
    #expect(TemplateCondition("{{empty}} == weekdays")?.holds(values) == false)
    for text in ["on", "{{on}} > 1", "!{{kind}} == weekdays", "{{}}", "{{a b}}", "{{on}} =="] {
      #expect(TemplateCondition(text) == nil, "\(text)")
    }
  }

  @Test func listsEachPresetAfterItsTemplateWithItsValues() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let listed = await (try builtIn(folders)).templates()
    let habits = listed.filter { $0.pack == "habits" }.map(\.id)
    #expect(
      habits == [
        "habits/daily-habit@6", "habits/daily-habit@6#meditation", "habits/daily-habit@6#reading",
        "habits/daily-habit@6#journal", "habits/quit-or-cut-down@5",
      ])
    let meditation = try #require(listed.first { $0.id.hasSuffix("#meditation") })
    #expect(meditation.name == "Meditation" && meditation.presetOf == "habits/daily-habit@6")
    func value(_ name: String) -> String? {
      meditation.params.first { $0.name == name }?.defaultValue
    }
    #expect(value("name") == "Meditation" && value("measure") == "true")
    #expect(value("measure_kind") == "minutes" && value("show_streak") == "false")
    let kind = try #require(meditation.params.first { $0.name == "measure_kind" })
    #expect(kind.askIf == "{{measure}}" && kind.optionLabels == ["Minutes", "A count"])
    #expect(listed.first { $0.id == "habits/daily-habit@6" }?.presetOf == nil)
    // What one tap logs follows the switches each starts with.
    let taps = Dictionary(uniqueKeysWithValues: listed.map { ($0.id, $0.presets) })
    #expect(taps["habits/daily-habit@6"] == ["Done"])
    #expect(taps["habits/daily-habit@6#meditation"] == ["Done · 10m"])
    #expect(taps["habits/daily-habit@6#reading"] == ["Done · 20"])
    #expect(taps["health/water@5"] == ["Glass · 250 mL", "Bottle · 500 mL"])
  }

  @Test func usesAPresetAsItsTemplateWithItsValues() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    #expect(
      try await library.useTemplate("habits/daily-habit#meditation", params: [:]) == "daily-habit")
    let text = try folders.text("trackers/daily-habit.md")
    #expect(
      text.contains("\ntemplate: habits/daily-habit@6\n")
        && text.contains("\ntitle: \"Meditation\"\n"))
    #expect(text.contains("field: dur, at_least: \"10m\", partial_credit: true}]"))
    #expect(
      text.contains("{id: minutes, label: \"Done · 10m\", value: done, fields: {dur: \"10m\"}}"))
    #expect(text.contains("streak: {enabled: false,") && !text.contains("cardinality"))
    // Its values are defaults: the person may still change them.
    _ = try await library.useTemplate(
      "habits/daily-habit@6#meditation", params: ["name": "Sit", "minutes": "20m"])
    let changed = try folders.text("trackers/daily-habit-2.md")
    #expect(changed.contains("\ntitle: \"Sit\"\n") && changed.contains("at_least: \"20m\""))
    await #expect(throws: LibraryError.notFound("habits/daily-habit#running")) {
      try await library.useTemplate("habits/daily-habit#running", params: [:])
    }
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func asksAScheduleOnlyUnderItsSwitch() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    // Without the switch the weekdays given are not asked, and the habit is due every day of
    // the week, with a goal of seven days a week.
    _ = try await library.useTemplate(
      "habits/daily-habit", params: ["name": "Stretch", "weekdays": "mon"])
    let plain = try folders.text("trackers/daily-habit.md")
    #expect(plain.contains("schedule:\n  - {from: 2026-12-15, count: 7, per: week}\n"))
    #expect(plain.contains("{from: 2026-12-15, period: week, measure: days, at_least: 7}"))
    #expect(
      !plain.contains("partial_credit")
        && plain.contains("{id: done, label: Done, value: done, toggle: true}"))
    #expect(!plain.contains("{id: skip"))
    let cases: [(params: [String: String], line: String)] = [
      (
        ["repeats": "weekdays", "weekdays": "mon,fri"],
        "{from: 2026-12-15, weekdays: [\"mon\", \"fri\"]}"
      ),
      (["repeats": "every_few_days", "every_days": "3"], "{from: 2026-12-15, every_days: 3}"),
      ([:], "{from: 2026-12-15, count: 3, per: week}"),
    ]
    for (number, item) in cases.enumerated() {
      let params = item.params.merging(["name": "Walk", "schedule": "true", "skip_pause": "true"]) {
        $1
      }
      _ = try await library.useTemplate("habits/daily-habit", params: params)
      let text = try folders.text("trackers/daily-habit-\(number + 2).md")
      #expect(text.contains("schedule:\n  - \(item.line)\n"), "\(text)")
      #expect(text.contains("{id: skip, label: Skip today, value: skipped}"))
      // Only a number of days a week sets the weekly goal.
      #expect(text.contains("measure: days, at_least: 3}") == item.params.isEmpty, "\(text)")
    }
    await #expect(throws: LibraryError.invalidArguments("weekdays")) {
      try await library.useTemplate(
        "habits/daily-habit",
        params: ["name": "Walk", "schedule": "true", "repeats": "weekdays", "weekdays": "monday"])
    }
  }

  @Test func refusesAConditionOnALaterOrUnknownParam() async throws {
    let template = #"""
      ---
      unicord: 1
      type: template
      name: asked
      title: Asked
      version: 1
      pack: test
      of: tracker
      params:
        first: {kind: check, default: false}
        second: {kind: count, default: 1}
      ask_if:
        KEY: "CONDITION"
      tracker:
        title: Asked
        value: {kind: count}
        fields:
          amount: {kind: count, label: "Up to {{second}}"}
      examples:
        - "- 1"
        - "- 2"
      ---
      Counts.
      """#
    let cases = [
      ("second", "{{first}}", ""), ("first", "{{second}}", "template_condition_invalid"),
      ("second", "{{third}}", "template_param_unknown"),
      ("third", "{{first}}", "template_param_unknown"),
      ("second", "{{first}} >= 2", "template_condition_invalid"),
    ]
    for (key, condition, code) in cases {
      let folders = try Folders()
      defer { folders.remove() }
      let text = template.replacing("KEY", with: key).replacing("CONDITION", with: condition)
      let library = try TemplateSwitchTests().pack(folders, text)
      if code.isEmpty {
        #expect(try await library.useTemplate("test/asked", params: ["second": "4"]) == "asked")
        #expect(!(try folders.text("trackers/asked.md")).contains("Up to"))
      } else {
        await #expect(throws: LibraryError.validationFailed(code), "\(key) \(condition)") {
          try await library.useTemplate("test/asked", params: [:])
        }
      }
    }
  }

  @Test func judgesAWeightGoalByItsDirection() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    // With no goal weight, a direction is not asked.
    _ = try await library.useTemplate("health/weight", params: ["direction": "up"])
    #expect(!(try folders.text("trackers/weight.md")).contains("goals:"))
    let cases = [
      ("down", "- {from: 2026-12-15, period: day, at_most: 72.5}"),
      ("up", "- {from: 2026-12-15, period: day, at_least: 72.5}"),
      ("near", "- {from: 2026-12-15, period: day, between: [\"= 72.5 - 1.5\", \"= 72.5 + 1.5\"]}"),
    ]
    for (number, item) in cases.enumerated() {
      _ = try await library.useTemplate(
        "health/weight", params: ["goal_weight": "72.5", "direction": item.0, "band": "1.5"])
      let text = try folders.text("trackers/weight-\(number + 2).md")
      #expect(text.contains("\n  target:\n    \(item.1)\nstreak"), "\(text)")
    }
    let summary = await library.templates().first { $0.id.hasPrefix("health/weight@") }
    let band = summary?.params.first { $0.name == "band" }
    #expect(band?.askIf == "{{direction}} == near")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func cutsDownOrQuitsAndCountsTheWayChosen() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    _ = try await library.useTemplate("habits/quit-or-cut-down", params: ["what": "Sweets"])
    let quit = try folders.text("trackers/quit-or-cut-down.md")
    #expect(quit.contains("  limit:\n    - {from: 2026-12-15, period: day, at_most: 0}\n"))
    #expect(
      quit.contains(
        "days_counted: {level: now, formula: \"days_between(date('2026-12-15'), today())\""))
    _ = try await library.useTemplate(
      "habits/quit-or-cut-down",
      params: [
        "what": "Coffee", "cut_down": "true", "limit": "3", "limit_period": "week",
        "slip_resets": "true",
      ])
    let cut = try folders.text("trackers/quit-or-cut-down-2.md")
    #expect(cut.contains("  limit:\n    - {from: 2026-12-15, period: \"week\", at_most: 3}\n"))
    #expect(!cut.contains("days_counted") && cut.contains("days_free:"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func takesAReadingInTheUnitAndWayEachPresetGives() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    let listed = await library.templates()
    let vitals = listed.filter { $0.pack == "vitals" }
    let base = "vitals/a-reading-each-day@1"
    #expect(
      vitals.map(\.id) == [
        base, "\(base)#resting-heart-rate", "\(base)#body-temperature", "\(base)#blood-oxygen",
        "\(base)#hrv", "vitals/blood-sugar@1",
      ])
    #expect(
      vitals.first?.packTitle == "Vitals"
        && vitals.dropFirst().prefix(4).allSatisfy { $0.presetOf == base }
        && vitals.last?.id == "vitals/blood-sugar@1" && vitals.last?.presetOf == nil)
    let presets: [(preset: String, title: String, unit: String)] = [
      ("resting-heart-rate", "Resting heart rate", "bpm"),
      ("body-temperature", "Body temperature", "degC"), ("blood-oxygen", "Blood oxygen", "%"),
      ("hrv", "HRV", "ms"),
    ]
    for (number, item) in presets.enumerated() {
      let slug = try await library.useTemplate(
        "vitals/a-reading-each-day#\(item.preset)", params: [:])
      #expect(slug == (number == 0 ? "a-reading-each-day" : "a-reading-each-day-\(number + 1)"))
      let text = try folders.text("trackers/\(slug).md")
      #expect(
        text.contains("\ntemplate: \(base)\n") && text.contains("\ntitle: \"\(item.title)\"\n"))
      #expect(text.contains("\nvalue: {kind: quantity, unit: \"\(item.unit)\"}\n"), "\(text)")
      // Only the name and the unit change: a day counts by its first reading, with no goal.
      #expect(text.contains("\naggregate: \"first\"\n") && !text.contains("goals:"), "\(text)")
      #expect(!text.contains("note:"))
    }
    // Each preset's unit is one the registry knows, written as its ID: nothing to report at all.
    let problems = await library.snapshot().problems
    #expect(problems.isEmpty, "\(problems.map { "\($0.path) \($0.code)" })")
  }

  @Test func judgesAReadingByTheGoalAndDayChosen() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    let template = "vitals/a-reading-each-day"
    // Your own asks for a name and a unit; neither has a default.
    await #expect(throws: LibraryError.invalidArguments("unit")) {
      try await library.useTemplate(template, params: ["name": "Readings"])
    }
    // A direction is asked beside the goal, and without a goal it writes none.
    _ = try await library.useTemplate(
      template, params: ["name": "Readings", "unit": "kg", "direction": "at_least"])
    let plain = try folders.text("trackers/a-reading-each-day.md")
    #expect(
      !plain.contains("goals:") && plain.contains("\nvalue: {kind: quantity, unit: \"kg\"}\n"))
    let cases = [
      ("at_most", "- {from: 2026-12-15, period: day, at_most: 60}"),
      ("at_least", "- {from: 2026-12-15, period: day, at_least: 60}"),
      ("near", "- {from: 2026-12-15, period: day, between: [\"= 60 - 2\", \"= 60 + 2\"]}"),
    ]
    for (number, item) in cases.enumerated() {
      _ = try await library.useTemplate(
        template,
        params: [
          "name": "Readings", "unit": "bpm", "goal": "60", "direction": item.0, "band": "2",
          "day_counts": "max", "note": "true",
        ])
      let text = try folders.text("trackers/a-reading-each-day-\(number + 2).md")
      #expect(text.contains("\n  target:\n    \(item.1)\nstreak"), "\(text)")
      #expect(text.contains("\naggregate: \"max\"\n") && text.contains("  note: {kind: text"))
    }
    // The panels follow the goal and how a day counts: the goal on the 30-day line, and a total
    // a week where the day is a total.
    let goal = try BuiltInPanelTests.panels(
      template, params: ["name": "R", "unit": "bpm", "goal": "60", "direction": "at_most"],
      tracker: "r")
    #expect(goal.count == 3 && goal[1].contains("goal: target") && goal[2].contains("7-day means"))
    let total = try BuiltInPanelTests.panels(
      template, params: ["name": "R", "unit": "steps", "day_counts": "sum"], tracker: "r")
    #expect(total.count == 3 && !total[1].contains("goal:") && total[2].contains("Total a week"))
    #expect(!total[2].contains("stat: mean"))
    let summary = await library.templates().first { $0.id == "vitals/a-reading-each-day@1" }
    let asked = Dictionary(
      uniqueKeysWithValues: (summary?.params ?? []).map { ($0.name, $0.askIf) })
    #expect(
      asked["direction"] == .some(nil) && asked["band"] == "{{goal}} and {{direction}} == near")
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func offersAlcoholOptionsOnlyWhenAlcoholIsTracked() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    let all = [
      "unit_size": "true", "drink_grams": "8", "free_days_goal": "true", "free_days": "3",
      "cutoff": "true", "cutoff_time": "15:00", "weekly_limit": "true", "weekly_drinks": "10",
    ]
    _ = try await library.useTemplate("health/caffeine-and-alcohol", params: all)
    let both = try folders.text("trackers/caffeine-and-alcohol.md")
    #expect(both.contains("help: \"One drink is 8 g of alcohol.\""))
    #expect(both.contains("days_meeting: \"= coalesce(alcohol, 0) == 0\", at_least: 3}\n"))
    #expect(
      both.contains(
        "alcohol-week:\n    - {from: 2026-12-15, period: week, field: alcohol, at_most: 10}\n")
    )
    #expect(!both.contains("size: {kind") && !both.contains("drinks_total"))
    #expect(both.contains("clock(entry.when) >= clock('15:00')\", then: warn"))
    _ = try await library.useTemplate(
      "health/caffeine-and-alcohol", params: all.merging(["track": "caffeine"]) { $1 })
    let caffeine = try folders.text("trackers/caffeine-and-alcohol-2.md")
    #expect(!caffeine.contains("  alcohol:") && !caffeine.contains("alcohol-week"))
    #expect(!caffeine.contains("One drink is") && caffeine.contains("clock('15:00')"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func worksOutDrinksFromSizeAndStrengthWhenAsked() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    let summary = await library.templates().first { $0.id == "health/caffeine-and-alcohol@6" }
    let asked = Dictionary(
      uniqueKeysWithValues: (summary?.params ?? []).map { ($0.name, $0.askIf) })
    #expect(asked["from_label"] == "{{track}} != caffeine")
    #expect(asked["drink_grams"] == "{{unit_size}} or {{from_label}}")
    // Without setting what one drink is, the default 10 g works the drinks out.
    _ = try await library.useTemplate(
      "health/caffeine-and-alcohol", params: ["from_label": "true", "weekly_limit": "true"])
    let label = try folders.text("trackers/caffeine-and-alcohol.md")
    #expect(label.contains("size: {kind: quantity, unit: mL, min: 0, label: Size}"))
    #expect(label.contains("* 0.789 / 10)\""))
    #expect(label.contains("field: drinks, at_most: 2}"))
    #expect(label.contains("field: drinks_total, at_most: 7}"))
    #expect(!label.contains("field: alcohol, at_most"))
    #expect(label.contains("fields: {drink: beer, alcohol: 1}"))
    // What one drink is, when set, takes the default's place.
    _ = try await library.useTemplate(
      "health/caffeine-and-alcohol",
      params: ["from_label": "true", "unit_size": "true", "drink_grams": "8"])
    #expect(try folders.text("trackers/caffeine-and-alcohol-2.md").contains("* 0.789 / 8)\""))
    // Tracking caffeine alone asks nothing about drinks and writes none of them.
    _ = try await library.useTemplate(
      "health/caffeine-and-alcohol", params: ["track": "caffeine", "from_label": "true"])
    let caffeine = try folders.text("trackers/caffeine-and-alcohol-3.md")
    #expect(!caffeine.contains("size: {kind") && !caffeine.contains("standard_drinks"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }
}
