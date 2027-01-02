import Foundation
import Testing
import UnicordEngine
import UnicordFormat

@testable import UnicordService

/// Medication on a schedule: each time a Today row with its own state, the times taken and due
/// each day, and taken of the times due over a span. The cases mirror the template's fixture
/// manifest, `templates/health/fixtures/medication.json`, named by case and variant.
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

  /// Today's rows as `<slot> <state>`, with `#<n>` for the entry each took, counted from 1.
  static func rows(_ formulas: Formulas) throws -> [String] {
    try #require(formulas.due()).map { row in
      let slot = try #require(row.slot)
      let clock = String(format: "%02d:%02d", slot.time.seconds / 3600, slot.time.seconds / 60 % 60)
      return "\(clock) \(slot.state.rawValue)" + (slot.entry.map { " #\($0.index + 1)" } ?? "")
    }
  }

  static func count(_ n: Double) -> FormulaValue { .number(n, unit: nil) }

  static let monday = Day("2026-12-14")!
  static let tuesday = Day("2026-12-15")!
  static let wednesday = BuiltInTodayTests.today

  @Test func eachTimeIsARowWithItsState() async throws {
    let cases: [(String, [String: String], [Int], (Int, Int), [String])] = [
      (
        "each-time-is-a-row-with-its-state", [:], [1, 2], (22, 30),
        ["08:00 onTime #1", "20:00 late #2"]
      ),
      ("the-evening-still-to-come", [:], [1], (12, 0), ["20:00 upcoming", "08:00 onTime #1"]),
      (
        "the-evening-overdue-comes-first", [:], [1], (21, 30), ["20:00 overdue", "08:00 onTime #1"]
      ),
      ("a-skipped-dose-takes-no-time", [:], [3, 2], (22, 30), ["08:00 overdue", "20:00 late #2"]),
      (
        "no-rows-on-a-day-not-named", ["days": "weekdays", "weekdays": "mon,fri"], [1, 2], (22, 30),
        []
      ),
    ]
    for (name, params, numbers, (hour, minute), rows) in cases {
      let folders = try Folders()
      defer { folders.remove() }
      let params = Self.scheduled.merging(params) { $1 }
      let used = try await Self.used(
        params, examples: [(Self.wednesday, numbers)], at: hour, minute, in: folders)
      #expect(try Self.rows(Self.formulas(used)) == rows, "\(name)")
    }
  }

  @Test func takenOfTheTimesDueCountsOnlyTheTimesDue() async throws {
    let examples = [(Self.monday, [1, 2]), (Self.tuesday, [1, 3]), (Self.wednesday, [1])]
    let cases: [(String, [String: String], taken: [Double], due: [Double], share: Double)] = [
      ("taken-of-the-times-due", [:], [0, 2, 1, 1], [0, 2, 2, 1], 80),
      (
        "a-day-not-named-counts-nothing", ["days": "weekdays", "weekdays": "mon,wed"],
        [0, 2, 0, 1], [0, 2, 0, 1], 100
      ),
    ]
    for (name, params, taken, due, share) in cases {
      let folders = try Folders()
      defer { folders.remove() }
      let used = try await Self.used(
        Self.scheduled.merging(params) { $1 }, examples: examples, at: 12, 0, in: folders)
      let formulas = try Self.formulas(used)
      let days = (0...3).map { Day("2026-12-13")!.adding(days: $0) }
      #expect(
        days.map { formulas.metric("times_taken", on: $0) } == taken.map(Self.count), "\(name)")
      #expect(days.map { formulas.metric("times_due", on: $0) } == due.map(Self.count), "\(name)")
      let week = try #require(DaySpan(first: Self.monday, last: Day("2026-12-20")!))
      #expect(
        formulas.metric("taken_of_due", over: week) == .number(share, unit: "%"), "\(name)")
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
