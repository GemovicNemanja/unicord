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

    // Today's ring: the pace of a day is its whole goal, and today stands 1000 mL behind it.
    let ring = panels[0]
    #expect(ring.chart == "ring" && ring.value == 1000 && ring.show == ["pace"])
    #expect(ring.pace == PanelToday.Pace(expected: 2000, elapsed: 1, days: 1, difference: -1000))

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

    let ring = panels[0]
    let pace = try #require(ring.pace)
    #expect(pace.expected == 64 && pace.elapsed == 1 && pace.days == 1)
    #expect(abs((pace.difference ?? 0) + 39.1) < 1e-9)

    // Tuesday's 1000 mL reads as 33.8 fl oz, short of the goal; Monday met it.
    let week = panels[1].buckets.suffix(3).map { $0.value.map { ($0 * 10).rounded() / 10 } }
    #expect(week == [64, 33.8, 24.9], "\(week)")
    #expect(panels[1].buckets.suffix(3).map(\.goal) == ["met", "missed", "open"])

    let days = panels[3]
    #expect(days.field == "days_met_oz" && days.buckets.last?.value == 1)
    #expect(days.buckets.last?.daysWithData == 3)
  }

  /// The cases of `templates/health/fixtures/water.json`, through a use: the examples logged on
  /// the days each case writes them, then read at its clock.
  @Test func computesWhatItsFixtureManifestSays() async throws {
    let day = Day("2026-12-16")!
    func used(_ params: [String: String], examples: [(Day, [Int])], at read: Int) async throws
      -> (TrackerToday, [PanelToday])
    {
      let folders = try Folders()
      defer { folders.remove() }
      let first = examples.map(\.0).min() ?? day
      let slug = try await Built.library(folders, at: Built.instant(first, 6, 0))
        .useTemplate("health/water", params: params, panels: .create(title: "My trackers"))
      let lines = try Built.examples("health/water")
      for (day, numbers) in examples {
        let library = try Built.library(folders, at: Built.instant(day, 23, 50))
        for number in numbers {
          _ = try await library.log(tracker: slug, line: lines[number - 1])
        }
      }
      let library = try Built.library(folders, at: read)
      let tracker = try #require(await library.snapshot().trackers.first { $0.slug == slug })
      return (tracker, try #require(await library.dashboards().first).panels)
    }
    let switches = ["other_drinks": "true", "caffeine": "true"]

    // still-open-today and pace-of-today: 750 of 2000 mL at 18:00, 1250 behind the day's pace.
    let (open, panels) = try await used(
      switches, examples: [(day, [1, 2])], at: Built.instant(day, 18, 0))
    #expect(open.goal?.state == .open && open.goal?.value?.number == 750)
    #expect(
      panels[0].pace == PanelToday.Pace(expected: 2000, elapsed: 1, days: 1, difference: -1250))

    // short-of-the-goal: the next morning, the closed day is missed with credit 0.375.
    let next = day.adding(days: 1)
    let (missed, missedPanels) = try await used(
      switches, examples: [(day, [1, 2])], at: Built.instant(next, 9, 0))
    let closed = try #require(missedPanels[1].buckets.last { $0.first == "2026-12-16" })
    #expect(closed.value == 750 && closed.goal == "missed" && missed.goal?.name == "daily")

    // in-fluid-ounces: the same 750 mL read as 25.3605 fl oz against 64.
    let (ounces, _) = try await used(
      switches.merging(["unit": "fl_oz"]) { $1 }, examples: [(day, [1, 2])],
      at: Built.instant(day, 18, 0))
    let value = try #require(ounces.goal?.value?.number)
    #expect(abs(value - 25.360517026382247) < 1e-9 && ounces.goal?.target?.number == 64)
    #expect(abs((ounces.goal?.fraction ?? 0) - 0.3962580785372226) < 1e-9)

    // days-a-week-at-the-goal: 2000 mL on Monday and 500 mL on Tuesday are one day at the goal,
    // in either unit.
    let monday = Day("2026-12-14")!
    for (params, field) in [
      ([String: String](), "days_met_ml"), (["unit": "fl_oz"], "days_met_oz"),
    ] {
      let (_, weeks) = try await used(
        params, examples: [(monday, [1, 1, 1, 1]), (monday.adding(days: 1), [1])],
        at: Built.instant(Day("2026-12-21")!, 9, 0))
      let week = try #require(
        weeks.first { $0.field == field }?.buckets.last { $0.first == "2026-12-14" })
      #expect(week.value == 1 && week.daysWithData == 2, "\(field)")
    }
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
