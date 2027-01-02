import Foundation
import Testing
import UnicordEngine
import UnicordFormat

@testable import UnicordService

/// Medication on a schedule, beyond what its fixture manifest's cases check: taken of the times due
/// as a share over a span and on its 28-day panel, every choice read with its panels drawn, the
/// slots a use writes, and no streak asked on a schedule.
@Suite struct MedicationTemplateTests {
  static let scheduled = ["medicine": "First medicine", "on_schedule": "true"]

  /// A use of Medication with `params` at 06:00 on the first day `examples` names, each day's
  /// examples logged that day by their number in the template's `examples`, from 1, then read at
  /// `hour`:`minute` on `day`. Today's are logged at the reading, so none is dated after it.
  static func used(
    _ params: [String: String], examples: [(Day, [Int])], on day: Day = BuiltInTodayTests.today,
    at hour: Int = 22, _ minute: Int = 30, in folders: Folders
  ) async throws -> (library: FolderLibrary, slug: String, now: Int) {
    let now = BuiltInTodayTests.instant(day, hour, minute)
    let lines = try BuiltInTodayTests.examples("health/medication")
    let first = examples.map(\.0).min() ?? day
    let slug = try await BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(first, 6, 0)
    ).useTemplate("health/medication", params: params)
    for (logged, numbers) in examples {
      let at = logged < day ? BuiltInTodayTests.instant(logged, 23, 50) : now
      let library = try BuiltInTodayTests.library(folders, at: at)
      for number in numbers {
        let line = lines[number - 1]
        if case .refused(let error, let diagnostics) = await library.record(
          tracker: slug, line: line)
        {
          Issue.record("\(line) refused: \(error) \(diagnostics.map(\.code))")
        }
      }
    }
    let library = try BuiltInTodayTests.library(folders, at: now)
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(params): \(errors.map { "\($0.path) \($0.code)" })")
    return (library, slug, now)
  }

  static func formulas(_ used: (library: FolderLibrary, slug: String, now: Int)) throws -> Formulas
  {
    let tracker = try #require(
      used.library.read(now: used.now).trackers.first { $0.slug == used.slug })
    return used.library.formulas(tracker, now: used.now)
  }

  static let monday = Day("2026-12-14")!
  static let tuesday = Day("2026-12-15")!
  static let wednesday = BuiltInTodayTests.today

  /// The share over the week of the `taken-of-the-times-due` case: 4 of 5 times, and 3 of 3 on
  /// a Monday and Wednesday schedule, whose Tuesday counts nothing.
  @Test func takenOfTheTimesDueIsAShareOfTheTimesDue() async throws {
    let examples = [(Self.monday, [1, 2]), (Self.tuesday, [1, 3]), (Self.wednesday, [1])]
    let cases: [([String: String], Double)] = [
      ([:], 80), (["days": "weekdays", "weekdays": "mon,wed"], 100),
    ]
    for (params, share) in cases {
      let folders = try Folders()
      defer { folders.remove() }
      let used = try await Self.used(
        Self.scheduled.merging(params) { $1 }, examples: examples, at: 12, 0, in: folders)
      let week = try #require(DaySpan(first: Self.monday, last: Day("2026-12-20")!))
      #expect(
        try Self.formulas(used).metric("taken_of_due", over: week) == .number(share, unit: "%"),
        "\(params)")
    }
  }

  @Test func theLast28DaysShowTakenOfTheTimesDue() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let used = try await Self.used(
      Self.scheduled,
      examples: [(Self.monday, [1, 2]), (Self.tuesday, [1, 3]), (Self.wednesday, [1])],
      at: 12, 0, in: folders)
    let panels = try await Self.offered(Self.scheduled, used, in: folders)
    #expect(
      panels.map(\.label) == [
        "This week", nil, "Taken of the times due in the last 28 days", nil,
      ])
    let share = try #require(panels.first { $0.field == "taken_of_due" })
    #expect(share.text?.text == "80 %" && share.drawn && !share.uncertain)
    #expect(share.first == "2026-11-19" && share.last == "2026-12-16")
  }

  /// The panels a use with `params` offers, written to a dashboard and read at the use's clock.
  static func offered(
    _ params: [String: String], _ used: (library: FolderLibrary, slug: String, now: Int),
    in folders: Folders
  ) async throws -> [PanelToday] {
    let written = try BuiltInPanelTests.panels(
      "health/medication", params: params, tracker: used.slug)
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    let file = """
      ---
      unicord: 1
      type: dashboard
      id: "3c9e1a47-8b2d-4f6a-9e0c-5d7b2a4f8e61"
      name: offered
      panels:
      \(FolderLibrary.indented(written, by: "  "))
      ---

      """
    try file.write(
      to: folders.data.appending(path: "dashboards/offered.md"), atomically: true, encoding: .utf8)
    let panels = try #require(await used.library.dashboards().first).panels
    #expect(panels.count == written.count)
    return panels
  }

  @Test func everyChoiceReadsAndComputesItsPanels() async throws {
    let choices: [[String: String]] = [
      ["medicine": "First medicine"],
      ["medicine": "First medicine", "show_streak": "true"],
      Self.scheduled,
      Self.scheduled.merging(["times": "07:00,12:00,17:00,22:00"]) { $1 },
      Self.scheduled.merging(["days": "weekdays", "weekdays": "mon,wed,fri"]) { $1 },
    ]
    for params in choices {
      let folders = try Folders()
      defer { folders.remove() }
      let used = try await Self.used(
        params, examples: [(Self.tuesday, [1, 3]), (Self.wednesday, [1, 2])], in: folders)
      let tracker = try #require(
        await used.library.snapshot().trackers.first { $0.slug == used.slug })
      #expect(tracker.sensitive && tracker.today?.text == "done", "\(params)")
      for metric in tracker.metrics {
        #expect(metric.value != nil && !metric.uncertain, "\(params): \(metric.name)")
      }
      for (index, panel) in try await Self.offered(params, used, in: folders).enumerated() {
        #expect(
          panel.drawn && !panel.uncertain && panel.problems.isEmpty,
          "\(params) panel \(index): \(panel.problems)")
      }
    }
  }

  @Test func writesTheTimesAndDaysAsSlots() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateSwitchTests().builtIn(folders)
    _ = try await library.useTemplate("health/medication", params: ["medicine": "First"])
    _ = try await library.useTemplate("health/medication", params: Self.scheduled)
    _ = try await library.useTemplate(
      "health/medication",
      params: Self.scheduled.merging(["times": "07:30", "days": "weekdays", "weekdays": "sat,sun"])
      { $1 })
    let plain = try folders.text("trackers/medication.md")
    #expect(!plain.contains("schedule:") && !plain.contains("times_"))
    #expect(plain.contains("template: health/medication@5") && plain.contains("sensitive"))
    let daily = try folders.text("trackers/medication-2.md")
    #expect(daily.contains(#"daily: true, at: ["08:00", "20:00"], window_minutes: 60"#))
    #expect(daily.contains("times_taken:") && daily.contains("taken_of_due:"))
    let weekend = try folders.text("trackers/medication-3.md")
    #expect(weekend.contains(#"weekdays: ["sat", "sun"], at: ["07:30"], window_minutes: 60"#))
    #expect(!weekend.contains("daily: true"))
  }

  @Test func aScheduleTakesAtMostFourTimes() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateSwitchTests().builtIn(folders)
    await #expect(throws: LibraryError.invalidArguments("times")) {
      try await library.useTemplate(
        "health/medication",
        params: Self.scheduled.merging(["times": "06:00,10:00,14:00,18:00,22:00"]) { $1 })
    }
  }

  @Test func aStreakIsAskedOnlyWithoutASchedule() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    // A streak over slots is not computed, so a scheduled use is not asked for one.
    let library = try TemplateSwitchTests().builtIn(folders)
    _ = try await library.useTemplate(
      "health/medication", params: ["medicine": "First", "show_streak": "true"])
    _ = try await library.useTemplate(
      "health/medication", params: Self.scheduled.merging(["show_streak": "true"]) { $1 })
    #expect(try folders.text("trackers/medication.md").contains("streak: {enabled: true,"))
    let scheduled = try folders.text("trackers/medication-2.md")
    #expect(scheduled.contains("streak: {skip: pause,") && !scheduled.contains("threshold"))
  }
}
