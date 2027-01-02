import Foundation
import Testing
import UnicordEngine
import UnicordFormat

@testable import UnicordService

/// Quit or cut down over two months, beyond what its fixture manifest's cases check: the free days
/// this month and this year shown against the days so far, and the money kept through every slip
/// whether or not a slip resets the count.
@Suite struct QuitTemplateTests {
  static let started = Day("2026-11-01")!
  static let slips = ["2026-11-05", "2026-12-10", "2026-12-20"].compactMap(Day.init)
  /// Thursday 31 December 2026, 10:00: nothing logged yet today.
  static let today = Day("2026-12-31")!

  /// The template used on its start day with its panels on a new dashboard, a slip logged at 21:40
  /// on each of `slips`, and the dashboard read on `today`.
  static func panels(_ params: [String: String], in folders: Folders) async throws
    -> [PanelToday]
  {
    let use = try BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(Self.started, 6, 0))
    let slug = try await use.useTemplate(
      "habits/quit-or-cut-down", params: params, panels: .create(title: "My trackers"))
    for day in Self.slips {
      let library = try BuiltInTodayTests.library(
        folders, at: BuiltInTodayTests.instant(day, 23, 50))
      if case .refused(let error, _) = await library.record(tracker: slug, line: "- 21:40 1") {
        Issue.record("\(day): \(error)")
      }
    }
    let library = try BuiltInTodayTests.library(
      folders, at: BuiltInTodayTests.instant(Self.today, 10, 0))
    let errors = await library.snapshot().problems.filter { $0.severity == .error }
    #expect(errors.isEmpty, "\(errors.map { "\($0.path) \($0.code)" })")
    return try #require(await library.dashboards().first).panels
  }

  static let money = ["what": "First habit", "money": "true", "cost_per_day": "6.50 EUR"]

  @Test func countsFreeDaysThisMonthAndYearAgainstTheDaysSoFar() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let panels = try await Self.panels(Self.money, in: folders)
    func free(_ label: String) -> String? {
      let row = panels.first { $0.label == label }?.table?.rows.first
      return row.map { "\(Int($0.values.first.flatMap { $0 } ?? -1)) of \($0.size)" }
    }
    // December's 30 full days held two slips; since 1 November, 60 days held three.
    #expect(free("Free days this month") == "28 of 30")
    #expect(free("Free days this year") == "57 of 60")
    let tiles = Dictionary(
      panels.compactMap { panel in panel.field.map { ($0, panel.text?.text) } },
      uniquingKeysWith: { first, _ in first })
    #expect(tiles["free_days"] == "57" && tiles["money_kept"] == "370.5 EUR")
    // The run since the slip on 20 December: 11 days, a duration past the first 3 days' hours,
    // with 3 to go to the next milestone of 14.
    let run = panels.first { $0.field == "free_for" }
    #expect(run?.duration == true && run?.value == 11 * 86_400)
    #expect(tiles["next_milestone"] == "14" && tiles["days_to_go"] == "3")
  }

  @Test func keepsTheMoneyWhenASlipResetsTheCount() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    var params = Self.money
    params["slip_resets"] = "true"
    let panels = try await Self.panels(params, in: folders)
    let fields = panels.compactMap(\.field)
    #expect(!fields.contains("free_days") && fields.contains("days_to_go"))
    #expect(panels.first { $0.field == "money_kept" }?.text?.text == "370.5 EUR")
  }

  @Test func showsEachDayAgainstTheLimitOnlyWhenCuttingDown() async throws {
    let quit = try BuiltInPanelTests.panels(
      "habits/quit-or-cut-down", params: ["what": "First habit"], tracker: "quit")
    #expect(!quit.contains { $0.contains("chart: bars, period: {rolling") })
    let cut = try BuiltInPanelTests.panels(
      "habits/quit-or-cut-down", params: ["what": "First habit", "cut_down": "true"],
      tracker: "quit")
    #expect(cut.contains { $0.contains("chart: bars, period: {rolling: \"30d\"}") })
  }
}
