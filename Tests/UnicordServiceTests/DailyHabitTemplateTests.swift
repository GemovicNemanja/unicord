import Foundation
import Testing
import UnicordFormat

@testable import UnicordService

/// The Daily habit template under each way it repeats and each thing it counts, with its switches:
/// each use writes a tracker that reads without an error, takes the lines it is meant for and
/// offers panels the engine computes; and the values its fixture manifest gives.
@Suite struct DailyHabitTemplateTests {
  struct Choice: Sendable, CustomStringConvertible {
    let params: [String: String]
    /// Lines logged, without their leading `- `.
    let lines: [String]
    /// The day each line is logged on, counted back from today; today for a line it leaves out.
    var back: [Int] = []

    var description: String {
      params.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
    }
  }

  static let done = ["07:10 done", "18:40 partial", "skipped // travelling"]

  static let choices = [
    Choice(params: [:], lines: done, back: [2, 1, 0]),
    Choice(
      params: ["repeats": "days_a_week", "days_per_week": "5"], lines: done, back: [2, 1, 0]),
    Choice(params: ["repeats": "weekdays", "weekdays": "mon,wed"], lines: done, back: [2, 1, 0]),
    Choice(
      params: ["repeats": "every_few_days", "every_days": "3"], lines: done, back: [2, 1, 0]),
    Choice(
      params: ["repeats": "days_a_month", "days_per_month": "12"], lines: done, back: [2, 1, 0]),
    Choice(params: ["counts": "times_a_day"], lines: ["07:10 done", "13:00 done"]),
    Choice(params: ["counts": "minutes", "minutes": "15m"], lines: ["07:10 done dur=10m"]),
    Choice(params: ["counts": "count", "daily_count": "20"], lines: ["21:30 done amount=12"]),
    Choice(
      params: ["time_of_day": "true", "part_of_day": "evening", "late_day": "true"],
      lines: ["21:30 done"]),
    Choice(params: ["detail": "true"], lines: ["21:30 done note=\"after lunch\""]),
    Choice(
      params: ["detail": "true", "detail_kind": "rating", "show_streak": "false"],
      lines: ["21:30 done rating=4"]),
    Choice(
      params: ["detail": "true", "detail_kind": "word", "detail_words": "easy,hard"],
      lines: ["21:30 done word=easy"]),
    Choice(
      params: ["skip_pause": "true", "days_off": "true", "days_off_count": "3"], lines: done,
      back: [2, 1, 0]),
  ]

  /// A use of Daily habit with `choice`'s params and its lines logged, its offered panels
  /// written to a dashboard, read at 22:30.
  static func used(_ choice: Choice, in folders: Folders) async throws -> (
    TrackerToday, [PanelToday]
  ) {
    let today = BuiltInTodayTests.today
    let start = today.adding(days: -(choice.back.max() ?? 0))
    let params = choice.params.merging(["name": "First habit"]) { first, _ in first }
    let slug = try await BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(start, 6, 0)
    ).useTemplate("habits/daily-habit", params: params)
    for (index, line) in choice.lines.enumerated() {
      let back = index < choice.back.count ? choice.back[index] : 0
      let library = try BuiltInTodayTests.library(
        folders, at: BuiltInTodayTests.instant(today.adding(days: -back), 23, 50))
      if case .refused(let error, let diagnostics) = await library.record(tracker: slug, line: line)
      {
        Issue.record("\(choice): \(line) refused: \(error) \(diagnostics.map(\.code))")
      }
    }
    let written = try BuiltInPanelTests.panels(
      "habits/daily-habit", params: params, tracker: slug)
    try FileManager.default.createDirectory(
      at: folders.data.appending(path: "dashboards"), withIntermediateDirectories: true)
    let file = """
      ---
      unicord: 1
      type: dashboard
      id: "3f9c2a71-5d4e-4b8a-9c1f-7e2d6b0a4c58"
      name: offered
      panels:
      \(FolderLibrary.indented(written, by: "  "))
      ---

      """
    try file.write(
      to: folders.data.appending(path: "dashboards/offered.md"), atomically: true, encoding: .utf8)
    let read = try BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(today, 22, 30))
    let snapshot = await read.snapshot()
    let errors = snapshot.problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(choice): \(errors.map { "\($0.path) \($0.code)" })")
    let tracker = try #require(snapshot.trackers.first { $0.slug == slug })
    let panels = try #require(await read.dashboards().first).panels
    #expect(panels.count == written.count, "\(choice)")
    return (tracker, panels)
  }

  /// The tracker file a use with `params` writes.
  static func written(_ params: [String: String]) async throws -> String {
    let folders = try Folders()
    defer { folders.remove() }
    let library = try TemplateSwitchTests().builtIn(folders)
    let slug = try await library.useTemplate(
      "habits/daily-habit", params: params.merging(["name": "First habit"]) { first, _ in first })
    return try folders.text("trackers/\(slug).md")
  }

  @Test(arguments: choices)
  func everyChoiceReadsAndComputesItsPanels(_ choice: Choice) async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (tracker, panels) = try await Self.used(choice, in: folders)
    for goal in tracker.goals {
      #expect(goal.state != .uncertain, "\(choice): \(goal.label) is uncertain")
    }
    #expect(!panels.isEmpty, "\(choice)")
    for (index, panel) in panels.enumerated() {
      #expect(
        panel.drawn && !panel.uncertain && panel.problems.isEmpty,
        "\(choice) panel \(index): \(panel.problems)")
    }
  }

  /// `partly-counts-the-day-and-keeps-the-streak`: a partial day counts toward the week and
  /// keeps the run.
  @Test func partlyCountsTheDayAndKeepsTheStreak() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let choice = Choice(
      params: [:], lines: ["07:10 done", "18:40 partial", "21:30 done"], back: [2, 1, 0])
    let tracker = try await Self.used(choice, in: folders).0
    let week = try #require(tracker.goals.first { $0.name == "weekly" })
    #expect(week.value?.number == 3 && week.target?.number == 7 && week.remaining?.number == 4)
    #expect(week.state == .open && week.measure == "days" && week.ends == "2026-12-20")
    #expect(tracker.streak == StreakToday(current: 3, best: 3, unit: "day", runs: 1))
    #expect(tracker.actions.map(\.label) == ["Done", "Partly"])
  }

  /// `times-a-day-two-of-three`: the day's entries against the times a day, 2 of 3 with 1 left.
  @Test func timesADayReadsTwoOfThree() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let choice = Choice(params: ["counts": "times_a_day"], lines: ["07:10 done", "13:00 done"])
    let tracker = try await Self.used(choice, in: folders).0
    let times = try #require(tracker.goal)
    #expect(times.name == "times" && times.measure == "entries" && times.period == "day")
    #expect(times.value?.number == 2 && times.target?.number == 3 && times.remaining?.number == 1)
    #expect(times.state == .open)
    #expect(tracker.actions.map(\.label) == ["Done once"])
  }

  /// `days-a-month-so-far`: the done days of the open month, a skipped day left out.
  @Test func daysAMonthCountsTheMonthSoFar() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let choice = Choice(
      params: ["repeats": "days_a_month", "days_per_month": "10", "skip_pause": "true"],
      lines: ["07:10 done", "skipped // travelling", "21:30 done"], back: [2, 1, 0])
    let tracker = try await Self.used(choice, in: folders).0
    let month = try #require(tracker.goal)
    #expect(month.name == "monthly" && month.period == "month" && month.ends == "2026-12-31")
    #expect(month.value?.number == 2 && month.target?.number == 10 && month.remaining?.number == 8)
  }

  /// `two-days-off-a-month`: the first miss is forgiven and the next two use the month's days
  /// off, so the run goes on; without days off the second miss ends it.
  @Test func daysOffKeepTheRunGoing() async throws {
    // 1 to 9 December done, 10 to 12 missed, 13 to 16 done.
    let back = Array(7...15).reversed() + Array(0...3).reversed()
    let lines = Array(repeating: "07:10 done", count: back.count)
    for (params, streak) in [
      (["days_off": "true"], StreakToday(current: 13, best: 13, unit: "day", runs: 1)),
      ([:], StreakToday(current: 4, best: 9, unit: "day", runs: 2)),
    ] {
      let folders = try Folders()
      defer { folders.remove() }
      let tracker = try await Self.used(
        Choice(params: params, lines: lines, back: back), in: folders
      ).0
      #expect(tracker.streak == streak, "\(params)")
    }
    let on = try await Self.written(["days_off": "true"])
    #expect(on.contains("freezes: {count: 2, per: month}"))
    #expect(!(try await Self.written([:])).contains("freezes"))
  }

  @Test func timeOfDayGroupsItByThePartOfTheDay() async throws {
    let evening = try await Self.written(["time_of_day": "true", "part_of_day": "evening"])
    #expect(evening.contains("\ngroup: \"Evening\"\n"))
    // The part of the day is asked only under its switch.
    #expect(!(try await Self.written(["part_of_day": "evening"])).contains("\ngroup:"))
  }

  @Test func eachDetailWritesItsOwnField() async throws {
    let cases: [(String, String)] = [
      ("note", "note: {kind: text, max_length: 200, label: Note}"),
      ("rating", "rating: {kind: scale, min: 1, max: 5, label: Rating}"),
      (
        "word",
        "word: {kind: choice, options: [\"easy\", \"okay\", \"hard\"], open: true, label: Word}"
      ),
    ]
    for (kind, field) in cases {
      let text = try await Self.written(["detail": "true", "detail_kind": kind])
      #expect(text.contains(field), "\(kind): \(text)")
      for (other, line) in cases where other != kind {
        #expect(!text.contains(line), "\(kind) also writes \(other)")
      }
    }
    let plain = try await Self.written(["detail_kind": "rating"])
    #expect(!plain.contains("rating:") && !plain.contains("note:") && !plain.contains("word:"))
  }
}
