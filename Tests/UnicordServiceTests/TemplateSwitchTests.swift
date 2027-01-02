import Foundation
import Testing
import UnicordStore

@testable import UnicordService

/// Switches, optional, date and list params, and titles on use (`spec/format/template.md`,
/// Params, Switches and Using a template).
@Suite struct TemplateSwitchTests {
  /// A pack of one template, written as `text`, beside the data folder.
  func pack(_ folders: Folders, _ text: String) throws -> FolderLibrary {
    let url = folders.root.appending(path: "templates/test/switches.md")
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: url)
    return try TemplateUseTests().library(
      folders, templates: folders.root.appending(path: "templates"))
  }

  func builtIn(_ folders: Folders) throws -> FolderLibrary {
    try TemplateUseTests().library(folders)
  }

  /// A template whose switches sit in block and flow style, first in a list item and last in a
  /// mapping, so every way a cut is made is used.
  static let switches = #"""
    ---
    unicord: 1
    type: template
    name: switches
    title: Switches
    version: 1
    pack: test
    of: tracker
    params:
      extra: {kind: check, default: false, label: Extra}
      limit: {kind: count, min: 0, required: false, label: Limit}
      mode: {kind: choice, options: [plain, rated], default: plain, label: Mode}
    tracker:
      title: Switches
      value: {kind: count}
      fields:
        note: {kind: text, only_if: "{{extra}}"}
        rating:
          kind: scale
          min: 1
          max: 5
          only_if: "{{mode}} == rated"
        kept: {kind: text, label: "Most {{limit}}"}
      goals:
        limit:
          - only_if: "{{limit}}"
            from: "{{created}}"
            period: day
            at_most: "{{limit}}"
      actions:
        - {id: one, label: One, value: 1}
        - {id: two, label: Two, value: 2, only_if: "!{{extra}}"}
        - id: three
          label: Three
          value: 3
          only_if: "{{extra}}"
      streak: {enabled: "{{extra}}", threshold: any}
    examples:
      - "- 1"
      - "- 2"
    ---
    Counts.

    """#

  @Test func settlesEverySwitchOff() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try pack(folders, Self.switches)
    #expect(try await library.useTemplate("test/switches", params: [:]) == "switches")
    let text = try folders.text("trackers/switches.md")
    #expect(!text.contains("only_if") && !text.contains("{{"), "\(text)")
    #expect(!text.contains("note:") && !text.contains("rating") && !text.contains("goals"))
    #expect(text.contains("\n  kept: {kind: text}\n") && !text.contains("three"))
    #expect(
      text.contains("\n  - {id: one, label: One, value: 1}\n  - {id: two, label: Two, value: 2}\n"))
    #expect(text.contains("streak: {enabled: false, threshold: any}"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func settlesEverySwitchOn() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try pack(folders, Self.switches)
    let params = ["extra": "true", "limit": "3", "mode": "rated"]
    #expect(try await library.useTemplate("test/switches", params: params) == "switches")
    let text = try folders.text("trackers/switches.md")
    #expect(!text.contains("only_if") && !text.contains("{{"), "\(text)")
    #expect(text.contains("\n  note: {kind: text}\n"))
    #expect(text.contains("\n  rating:\n    kind: scale\n    min: 1\n    max: 5\n  kept:"))
    #expect(text.contains("kept: {kind: text, label: \"Most 3\"}"))
    #expect(
      text.contains("\n    - from: 2026-12-15\n      period: day\n      at_most: 3\n"), "\(text)")
    #expect(!text.contains("id: two"))
    #expect(text.contains("\n  - id: three\n    label: Three\n    value: 3\nstreak:"))
    #expect(text.contains("streak: {enabled: true, threshold: any}"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func refusesAConditionItCannotRead() async throws {
    for (condition, code) in [
      ("{{extra}} > 3", "template_condition_invalid"), ("extra", "template_condition_invalid"),
      ("!{{extra}} == true", "template_condition_invalid"), ("{{nope}}", "template_param_unknown"),
    ] {
      let folders = try Folders()
      defer { folders.remove() }
      let text = Self.switches.replacing(
        #"note: {kind: text, only_if: "{{extra}}"}"#,
        with: #"note: {kind: text, only_if: "\#(condition)"}"#)
      let library = try pack(folders, text)
      await #expect(throws: LibraryError.validationFailed(code), "\(condition)") {
        try await library.useTemplate("test/switches", params: [:])
      }
      #expect(
        !FileManager.default.fileExists(atPath: folders.data.appending(path: "trackers").path))
    }
  }

  @Test func turnsOnWatersOptions() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    #expect(try await library.useTemplate("health/water", params: [:]) == "water")
    let plain = try folders.text("trackers/water.md")
    #expect(!plain.contains("drink:") && !plain.contains("caffeine:") && !plain.contains("\nday:"))
    #expect(plain.contains("streak: {enabled: false,"))
    let params = [
      "other_drinks": "true", "caffeine": "true", "late_day": "true", "show_streak": "true",
    ]
    #expect(try await library.useTemplate("health/water", params: params) == "water-2")
    let all = try folders.text("trackers/water-2.md")
    #expect(all.contains("\n  drink: {kind: choice, options: [water, tea, juice, milk, other]"))
    #expect(all.contains("\n  caffeine: {kind: quantity, unit: mg, label: Caffeine}\n"))
    #expect(all.contains("\nday: {rollover: \"04:00\"}\n"))
    #expect(all.contains("{id: tea, label: Tea, value: \"250 mL\", fields: {drink: tea}}"))
    #expect(all.contains("streak: {enabled: true,"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func leavesAnOptionalGoalOutUntilItIsGiven() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    #expect(try await library.useTemplate("health/weight", params: [:]) == "weight")
    #expect(!(try folders.text("trackers/weight.md")).contains("goals"))
    #expect(
      try await library.useTemplate("health/weight", params: ["goal_weight": "72.5"]) == "weight-2")
    #expect(
      try folders.text("trackers/weight-2.md").contains(
        "  target:\n    - {from: 2026-12-15, period: day, at_most: 72.5}\n"))
    let summary = await library.templates().first { $0.id.hasPrefix("health/weight@") }
    let goal = summary?.params.first { $0.name == "goal_weight" }
    #expect(goal?.optional == true && goal?.defaultValue == nil)
    #expect(summary?.params.first { $0.name == "unit" }?.optional == false)
  }

  @Test func startsADateOnTheDayOfUse() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    let summary = await library.templates().first { $0.id.hasPrefix("habits/quit-or-cut-down@") }
    #expect(summary?.params.first { $0.name == "started" }?.defaultValue == "2026-12-15")
    _ = try await library.useTemplate("habits/quit-or-cut-down", params: ["what": "Sweets"])
    let today = try folders.text("trackers/quit-or-cut-down.md")
    #expect(today.contains("  limit:\n    - {from: 2026-12-15, period: day, at_most: 0}\n"))
    #expect(!today.contains("money_kept") && !today.contains("craving:"))
    _ = try await library.useTemplate(
      "habits/quit-or-cut-down",
      params: [
        "what": "Smoking", "started": "2026-12-01", "money": "true", "cost_per_day": "8 EUR",
        "cravings": "true",
      ])
    let earlier = try folders.text("trackers/quit-or-cut-down-2.md")
    #expect(earlier.contains("  limit:\n    - {from: 2026-12-01, period: day, at_most: 0}\n"))
    #expect(earlier.contains("formula: \"days_free * 8 EUR\""))
    #expect(earlier.contains("{id: craving, label: Craving, value: 0, fields: {craving: 3}}"))
    await #expect(throws: LibraryError.invalidArguments("started")) {
      try await library.useTemplate(
        "habits/quit-or-cut-down", params: ["what": "Tea", "started": "yesterday"])
    }
  }

  @Test func bindsAListIntoOptions() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    _ = try await library.useTemplate("body/symptoms", params: [:])
    #expect(
      try folders.text("trackers/symptoms.md").contains(
        "symptom: {kind: choice, options: [\"headache\", \"back_pain\"], open: true"))
    _ = try await library.useTemplate(
      "body/symptoms", params: ["symptoms": "tinnitus, back_pain,\"dizzy\""])
    #expect(
      try folders.text("trackers/symptoms-2.md").contains(
        "options: [\"tinnitus\", \"back_pain\", \"dizzy\"]"))
    for refused in ["Back pain", "a,,b", "\"open", ""] {
      await #expect(throws: LibraryError.invalidArguments("symptoms"), "\(refused)") {
        try await library.useTemplate("body/symptoms", params: ["symptoms": refused])
      }
    }
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func digestionNamesItsTypesAndLogsThemAsChosen() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    // Barebones: the seven types in plain words, one button each, and nothing else to fill in.
    _ = try await library.useTemplate("body/digestion", params: [:])
    let plain = try folders.text("trackers/digestion.md")
    #expect(
      plain.contains(
        "labels: [\"hard lumps\", \"lumpy\", \"cracked\", \"smooth\", \"soft pieces\", "
          + "\"mushy\", \"watery\"]"))
    #expect(plain.contains("{id: type-7, label: \"7\", value: 7}"))
    #expect(plain.contains("color: green") && !plain.contains("sensitivity"))
    for field in ["urgency", "pain", "bloating", "ate", "blood", "note"] {
      #expect(!plain.contains("\n  \(field): "), "\(field)")
    }
    #expect(!plain.contains("fields:") && plain.contains("polarity: neutral"))
    // Its panels: times a day and the mix of types, and the two lines once pain and bloating
    // are on.
    let panels = { (params: [String: String]) in
      try BuiltInPanelTests.panels("body/digestion", params: params, tracker: "digestion")
    }
    #expect(try panels([:]).count == 2)
    #expect(try panels(["pain_and_bloating": "true"]).count == 4)
    let tracker = try #require(await library.snapshot().trackers.first { $0.slug == "digestion" })
    #expect(tracker.actions.map(\.label) == ["1", "2", "3", "4", "5", "6", "7"])
    #expect(tracker.actions.allSatisfy { $0.oneTap })
    // One list instead of buttons, renamed types, and every switch on.
    _ = try await library.useTemplate(
      "body/digestion",
      params: [
        "log_with": "list", "types": "one,two,three,four,five,six,\"seven and up\"",
        "urgency": "true", "pain_and_bloating": "true", "what_you_ate": "true",
        "foods": "beans,dairy", "blood": "true", "note": "true",
      ])
    let full = try folders.text("trackers/digestion-2.md")
    #expect(!full.contains("actions:") && full.contains("\"seven and up\"]"))
    #expect(full.contains("ate: {kind: choice, multiple: true, options: [\"beans\", \"dairy\"]"))
    for field in ["urgency", "pain", "bloating", "blood", "note"] {
      #expect(full.contains("\n  \(field): "), "\(field)")
    }
    let listed = try #require(
      await library.snapshot().trackers.first { $0.slug == "digestion-2" })
    #expect(listed.actions.isEmpty)
    // The scale has seven points, so six names or eight are refused.
    for refused in ["a,b,c,d,e,f", "a,b,c,d,e,f,g,h"] {
      await #expect(throws: LibraryError.invalidArguments("types"), "\(refused)") {
        try await library.useTemplate("body/digestion", params: ["types": refused])
      }
    }
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func caffeineAndAlcoholTrackWhatIsChosen() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    for track in ["caffeine", "alcohol", "both"] {
      _ = try await library.useTemplate("health/caffeine-and-alcohol", params: ["track": track])
    }
    let caffeine = try folders.text("trackers/caffeine-and-alcohol.md")
    #expect(caffeine.contains("caffeine: {kind: quantity") && !caffeine.contains("alcohol: {"))
    #expect(!caffeine.contains("id: beer") && !caffeine.contains("streak:"))
    let alcohol = try folders.text("trackers/caffeine-and-alcohol-2.md")
    #expect(!alcohol.contains("caffeine: {") && alcohol.contains("id: beer"))
    let both = try folders.text("trackers/caffeine-and-alcohol-3.md")
    #expect(both.contains("caffeine: {kind: quantity") && both.contains("alcohol: {kind: quantity"))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map(\.code))")
  }

  @Test func numbersATitleOnlyWhenATrackerHasIt() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try builtIn(folders)
    _ = try await library.useTemplate("habits/daily-habit", params: ["name": "Read"])
    #expect(
      try await library.useTemplate("habits/daily-habit", params: ["name": "Stretch"])
        == "daily-habit-2")
    #expect(
      try await library.useTemplate("habits/daily-habit", params: ["name": "Read"])
        == "daily-habit-3")
    let names = await library.snapshot().trackers.map { "\($0.slug)=\($0.name)" }.sorted()
    #expect(names == ["daily-habit-2=Stretch", "daily-habit-3=Read 2", "daily-habit=Read"])
  }
}
