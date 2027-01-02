import Foundation
import Testing
import UnicordEngine
import UnicordFormat

@testable import UnicordService

/// A built-in whose day counts its highest reading: several readings of one day never add up, a
/// week adds up each day's highest, and the days at the goal count each day once.
@Suite struct BuiltInHighestReadingTests {
  /// Readings from Thursday 10 December, the day of use, to today, Wednesday 16 December: one on
  /// Friday at the goal, two on Monday whose higher one meets it, one on Tuesday below it, and
  /// two today, so far below it.
  static let readings: [(back: Int, line: String)] = [
    (5, "20:00 8000"), (2, "09:10 3200"), (2, "21:30 9100"), (1, "22:00 5400"), (0, "12:40 4100"),
    (0, "18:20 6240"),
  ]

  static func used(_ folders: Folders, params: [String: String] = [:]) async throws -> (
    TrackerToday, [PanelToday]
  ) {
    let today = BuiltInTodayTests.today
    let start = today.adding(days: -6)
    let slug = try await BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(start, 6, 0)
    ).useTemplate("health/steps", params: params, panels: .create(title: "My trackers"))
    for (back, line) in readings {
      let library = try BuiltInTodayTests.library(
        folders, at: BuiltInTodayTests.instant(today.adding(days: -back), 23, 50))
      if case .refused(let error, let codes) = await library.record(tracker: slug, line: line) {
        Issue.record("\(line) refused: \(error) \(codes.map(\.code))")
      }
    }
    let library = try BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(today, 22, 30))
    let snapshot = await library.snapshot()
    #expect(snapshot.problems.filter { $0.severity == .error }.isEmpty)
    let tracker = try #require(snapshot.trackers.first { $0.slug == slug })
    let panels = try #require(await library.dashboards().first).panels
    return (tracker, panels)
  }

  @Test func aDayCountsItsHighestReadingAndAWeekAddsTheDays() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (tracker, panels) = try await Self.used(folders)

    // Today's two readings: the later one, 6240 of 8000 so far, 1760 to go.
    let goal = try #require(tracker.goal)
    #expect(tracker.today?.number == 6240 && goal.value?.number == 6240)
    #expect(goal.state == .open && goal.target?.number == 8000 && goal.remaining?.number == 1760)
    #expect(tracker.color == "green" && tracker.streak == nil)
    #expect(panels.count == 6)

    // The last 7 days, each day its highest reading; Thursday to Sunday hold none.
    let week = panels[1].buckets.map(\.value)
    #expect(week == [nil, 8000, nil, nil, 9100, 5400, 6240], "\(week)")
    #expect(
      panels[1].buckets.map(\.goal) == [
        "missed", "met", "missed", "missed", "met", "missed", "open",
      ])

    // Days at the goal in the last 30: Friday and Monday, of the 4 days logged.
    #expect(panels[2].value == 2 && panels[2].daysWithData == 4, "\(panels[2])")

    // This week's steps add up each day's highest: 9100 + 5400 + 6240; last week's, 8000.
    let weeks = panels[4].buckets.suffix(2).map(\.value)
    #expect(weeks == [8000, 20740], "\(weeks)")

    // By month: December so far, 2 days at the goal of 4 logged.
    let december = try #require(panels[5].buckets.last)
    #expect(december.first == "2026-12-01" && december.value == 2 && december.daysWithData == 4)
  }

  @Test func judgedByTheWeekAWeekGoalAddsUpEachDaysHighest() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (tracker, panels) = try await Self.used(folders, params: ["judge_by_week": "true"])

    // Today still shows the day against the daily goal; the week goal stands beside it.
    #expect(tracker.goal?.name == "daily" && tracker.goal?.value?.number == 6240)
    #expect(tracker.goals.map(\.name) == ["daily", "weekly"])
    let weekly = try #require(tracker.goals.last)
    #expect(weekly.value?.number == 20740 && weekly.target?.number == 56000)
    #expect(weekly.state == .open && weekly.remaining?.number == 35260)

    // The week ring and the week's progress take the place of today's ring and the 7 days.
    #expect(panels.count == 6)
    #expect(panels.prefix(2).map(\.chart) == ["ring", "progress"])
    for panel in panels.prefix(2) {
      #expect(panel.value == 20740 && panel.goal?.name == "weekly", "\(panel)")
      #expect(panel.goal?.target == 56000 && panel.goal?.remaining == 35260)
    }
  }
}
