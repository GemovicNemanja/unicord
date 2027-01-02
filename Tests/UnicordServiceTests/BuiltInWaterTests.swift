import Foundation
import Testing
import UnicordEngine
import UnicordFormat

@testable import UnicordService

/// Water in either unit: its goal and buttons follow the unit chosen on use, today's ring shows
/// its pace, and the days a week at the goal count each day once.
@Suite struct BuiltInWaterTests {
  typealias Built = BuiltInTodayTests

  /// What a use logs from Thursday 10 December, the day of use, to today, Wednesday
  /// 16 December, as lines counted back from today, then the buttons tapped today.
  struct Days {
    var lines: [(back: Int, line: String)]
    var taps: [String]
  }

  static func used(_ folders: Folders, params: [String: String], days: Days) async throws -> (
    TrackerToday, [PanelToday], [LoggedEntry]
  ) {
    let start = Built.today.adding(days: -6)
    let slug = try await Built.library(folders, at: Built.instant(start, 6, 0))
      .useTemplate("health/water", params: params, panels: .create(title: "My trackers"))
    for (back, line) in days.lines {
      let library = try Built.library(
        folders, at: Built.instant(Built.today.adding(days: -back), 23, 50))
      if case .refused(let error, let codes) = await library.record(tracker: slug, line: line) {
        Issue.record("\(line) refused: \(error) \(codes.map(\.code))")
      }
    }
    var tapped: [LoggedEntry] = []
    for tap in days.taps {
      let library = try Built.library(folders, at: Built.instant(Built.today, 12, 0))
      tapped.append(try await library.perform(action: tap, tracker: slug))
    }
    let library = try Built.library(folders, at: Built.instant(Built.today, 22, 30))
    let snapshot = await library.snapshot()
    #expect(snapshot.problems.filter { $0.severity == .error }.isEmpty, "\(snapshot.problems)")
    let tracker = try #require(snapshot.trackers.first { $0.slug == slug })
    let panels = try #require(await library.dashboards().first).panels
    return (tracker, panels, tapped)
  }

  /// In mL: Friday at the goal in two drinks, Saturday short of it, Monday over it, a logged zero
  /// on Tuesday, and today a glass in the morning, then a Bottle and a Glass.
  static let millilitres = Days(
    lines: [
      (5, "08:00 1500 mL"), (5, "18:00 500 mL"), (4, "10:00 1000 mL"), (2, "08:00 1500 mL"),
      (2, "19:00 750 mL"), (1, "22:00 0 mL"), (0, "07:48 250 mL"),
    ],
    taps: ["bottle", "glass"])

  @Test func inMillilitresTheRingShowsItsPaceAndTheWeeksCountDaysAtTheGoal() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (tracker, panels, taps) = try await Self.used(
      folders, params: [:], days: Self.millilitres)

    // The buttons log 500 mL and 250 mL; today is 1000 of 2000 mL, 1000 to go.
    #expect(taps.map { String($0.line.prefix { $0 != "^" }) } == ["500 mL ", "250 mL "])
    #expect(tracker.actions.map(\.label) == ["Glass", "Bottle"])
    #expect(tracker.color == "sky" && tracker.streak == nil)
    #expect(tracker.today?.text == "1000 mL")
    let goal = try #require(tracker.goal)
    #expect(goal.state == .open && goal.target?.number == 2000 && goal.remaining?.number == 1000)
    #expect(goal.target?.unit == "mL")
    #expect(panels.count == 4, "\(panels.map(\.chart))")

    // Today's ring: at 22:30, 18.5 of the 24 hours since the 04:00 day start have passed, so the
    // pace is that share of 2000 mL, and today's 1000 mL stands behind it.
    let ring = panels[0]
    #expect(ring.chart == "ring" && ring.value == 1000 && ring.show == ["pace"])
    let share = 18.5 / 24
    #expect(
      ring.pace
        == PanelToday.Pace(
          expected: 2000 * share, elapsed: 1, days: 1, share: share,
          difference: 1000 - 2000 * share))

    // The last 7 days, each day's total; Thursday holds none, Tuesday a logged zero.
    let week = panels[1].buckets.map(\.value)
    #expect(week == [nil, 2000, 1000, nil, 2250, 0, 1000], "\(week)")
    #expect(
      panels[1].buckets.map(\.goal) == [
        "missed", "met", "missed", "missed", "met", "missed", "open",
      ])
    #expect(panels[2].buckets.count == 30 && panels[2].show == ["coverage"])

    // Days a week at the goal: Friday last week, Monday this week; today is not there yet.
    let days = panels[3]
    #expect(days.chart == "bars" && days.bucket == "week" && days.field == "days_met_ml")
    let weeks = days.buckets.suffix(2)
    #expect(weeks.map(\.first) == ["2026-12-07", "2026-12-14"])
    #expect(weeks.map(\.value) == [1, 1] && weeks.map(\.daysWithData) == [2, 3], "\(weeks)")
  }

  /// In fl oz: Monday at the goal, Tuesday an amount written in mL, and today a Bottle and a
  /// Glass.
  static let ounces = Days(
    lines: [(2, "09:00 64 fl_oz_us"), (1, "10:00 1000 mL")], taps: ["bottle", "glass"])

  @Test func inFluidOuncesTheGoalAndButtonsTakeThatUnit() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let (tracker, panels, taps) = try await Self.used(
      folders, params: ["unit": "fl_oz"], days: Self.ounces)

    // The file holds the unit, its goal and its buttons, and none of the mL ones.
    let text = try folders.text("trackers/water.md")
    #expect(text.contains("value: {kind: quantity, dimension: volume, unit: \"fl_oz_us\"}"))
    #expect(text.contains("at_least: 64}"))
    #expect(text.contains("{id: glass, label: Glass, value: \"8 fl_oz_us\"}"))
    #expect(text.contains("{id: bottle, label: Bottle, value: \"16.9 fl_oz_us\"}"))
    #expect(text.contains("count(day_water >= 64 fl_oz_us)"))
    #expect(!text.contains("\"250 mL\"") && !text.contains("days_met_ml") && !text.contains("2000"))

    // Today: a Bottle and a Glass, 24.9 of 64 fl oz.
    #expect(taps.map { String($0.line.prefix { $0 != "^" }) } == ["16.9 fl_oz_us ", "8 fl_oz_us "])
    #expect(tracker.actions.map(\.label) == ["Glass", "Bottle"])
    let goal = try #require(tracker.goal)
    #expect(goal.target?.number == 64 && goal.target?.unit == "fl_oz_us")
    let value = try #require(goal.value?.number)
    #expect(abs(value - 24.9) < 1e-9 && goal.state == .open)

    // At 22:30 the pace is 18.5 of the day's 24 hours of 64 fl oz.
    let ring = panels[0]
    let pace = try #require(ring.pace)
    #expect(pace.expected == 64 * 18.5 / 24 && pace.elapsed == 1 && pace.days == 1)
    #expect(abs((pace.difference ?? 0) - (24.9 - 64 * 18.5 / 24)) < 1e-9)

    // Tuesday's 1000 mL reads as 33.8 fl oz, short of the goal; Monday met it.
    let week = panels[1].buckets.suffix(3).map { $0.value.map { ($0 * 10).rounded() / 10 } }
    #expect(week == [64, 33.8, 24.9], "\(week)")
    #expect(panels[1].buckets.suffix(3).map(\.goal) == ["met", "missed", "open"])

    let days = panels[3]
    #expect(days.field == "days_met_oz" && days.buckets.last?.value == 1)
    #expect(days.buckets.last?.daysWithData == 3)
  }

  @Test func otherDrinksAndCaffeineAddATeaButtonAndADailyCaffeineBar() async throws {
    let folders = try Folders()
    defer { folders.remove() }
    let days = Days(
      lines: [(0, "07:48 500 mL"), (0, "12:30 250 mL drink=tea caffeine=45")], taps: ["tea"])
    let (tracker, panels, taps) = try await Self.used(
      folders, params: ["other_drinks": "true", "caffeine": "true"], days: days)

    // Tea counts toward the goal; its caffeine is a value of its own.
    #expect(tracker.actions.map(\.label) == ["Glass", "Bottle", "Tea"])
    #expect(taps.first?.line.hasPrefix("250 mL drink=tea ") == true)
    #expect(tracker.goal?.value?.number == 1000)
    #expect(panels.count == 5 && panels[4].field == "caffeine")
    #expect(panels[4].buckets.last?.value == 45, "\(panels[4].buckets.map(\.value))")
  }
}
