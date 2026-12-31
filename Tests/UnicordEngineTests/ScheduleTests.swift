import Testing
import UnicordFormat

@testable import UnicordEngine

/// The schedule families and modifiers the reader takes, and the streaks and Today rows it leaves
/// out rather than guesses (`spec/engine/schedules.md`).
@Suite struct ScheduleTests {
  typealias Fixture = TodayNumbersTests

  static func schedule(_ versions: String) throws -> Schedule {
    try #require(try Fixture.rules("schedule:\n" + versions).schedule)
  }

  static func formulas(_ keys: String, _ days: [String: [String]] = [:], now: String = "12:00")
    throws -> Formulas
  {
    let rules = try Fixture.rules(keys)
    let history = History(
      rules: rules, readings: try Fixture.readings(days, rules), today: Fixture.today)
    let clock = try #require(ClockTime(now))
    let instant = Fixture.boundary.resolve(clock, offsetSeconds: nil, under: Fixture.today).settled
    return Formulas(history: history, boundary: Fixture.boundary, now: instant)
  }

  @Test func readsEachFamily() throws {
    let read = try Self.schedule(
      """
        - {from: 2026-12-01, every_days: 3, due_window_days: 1}
        - {from: 2026-12-05, due: "weekday(d) <= 5"}
      """)
    #expect(read.supported && read.unit == .day && !read.intervals)
    #expect(read.versions[0].family == .everyDays(3) && read.versions[0].window == 1)
    #expect(read.versions[1].window == nil)
    let days = try Self.schedule("  - {from: 2026-12-01, after_last: \"7d\"}")
    #expect(days.versions[0].family == .interval(.days(7)) && days.intervals && days.unit == nil)
    let hours = try Self.schedule("  - {from: 2026-12-01, after_last: \"1d12h\"}")
    #expect(hours.versions[0].family == .interval(.seconds(129_600)))
    let alias = try Self.schedule("  - {from: 2026-12-01, after_last_days: 30}")
    #expect(alias.versions[0].family == .interval(.days(30)))
  }

  @Test(arguments: [
    "  - {from: 2026-12-01, every_days: \"= 2 + 1\"}",
    "  - {from: 2026-12-01, after_last: \"= 3\"}",
    "  - {from: 2026-12-01, due: \"weekday(d) <=\"}",
    "  - {from: 2026-12-01, daily: true, lead: \"1d\"}",
    "  - {from: 2026-12-01, daily: true}\n  - {from: 2026-12-10, after_last_days: 2}",
    "  - {from: 2026-12-01, daily: true, at: [\"08:00\"]}",
    "  - {from: 2026-12-01, daily: true, at: [\"08:00\"], window_minutes: 30, due_window_days: 1}",
    "  - {from: 2026-12-01, count: 3, per: week, at: [\"08:00\"], window_minutes: 30}",
    "  - {from: 2026-12-01, after_last_days: 2, at: [\"08:00\"], window_minutes: 30}",
    "  - {from: 2026-12-01, daily: true, at: [\"08:00\", \"08:00\"], window_minutes: 30}",
    "  - {from: 2026-12-01, daily: true, at: \"= times\", window_minutes: 30}",
  ])
  func leavesOutWhatItDoesNotEvaluate(_ versions: String) throws {
    let text = """
      ---
      unicord: 1
      type: tracker
      id: "708ee581-1e7b-47b7-b667-118d25a330b9"
      name: t
      schedule:
      \(versions)
      ---

      """
    let frontmatter = try #require(
      FileLoader.load(Array(text.utf8), file: "trackers/t.md").frontmatter)
    #expect(TrackerRules(frontmatter).schedule?.supported == false)
  }

  @Test func readsSlotsInClockOrder() throws {
    let read = try Self.schedule(
      "  - {from: 2026-12-01, weekdays: [mon, wed], at: [\"20:00\", \"08:00\"], window_minutes: 45}"
    )
    #expect(read.supported)
    let times = try ["08:00", "20:00"].map { try #require(ClockTime($0)) }
    #expect(read.versions[0].slots == times && read.versions[0].slotWindowMinutes == 45)
  }

  static let twice = """
    value: {kind: check}
    schedule:
      - {from: 2026-12-01, daily: true, at: ["08:00", "20:00"], window_minutes: 60}
    streak: {enabled: true}
    """

  @Test func leavesOutWhatSlotsCannotJudge() throws {
    // Whether a day with some of its slots taken keeps a streak is not judged.
    let formulas = try Self.formulas(Self.twice, ["2026-12-16": ["08:10 done"]])
    #expect(formulas.streak() == nil && formulas.history.streak() == nil)
    #expect(formulas.slots(on: Fixture.today)?.map(\.state) == [.onTime, .upcoming])
    // An eligible entry without a time has no place among the slots.
    #expect(try Self.formulas(Self.twice, ["2026-12-16": ["done"]]).slots(on: Fixture.today) == nil)
    #expect(try Self.formulas(Self.twice, ["2026-12-16": ["done"]]).due() == nil)
    let partitioned = try Self.formulas(
      Self.twice + "\nfields:\n  side: {kind: choice, options: [left, right]}\npartition_by: side")
    #expect(partitioned.slots(on: Fixture.today) == nil)
    let predicate = try Self.formulas(
      Self.twice.replacing(
        "{enabled: true}", with: "{enabled: true, threshold: \"= value == true\"}"))
    #expect(predicate.slots(on: Fixture.today) == nil)
  }

  @Test func readsSlotsOfItsOwnTrackerOnly() throws {
    let formulas = try Self.formulas(Self.twice, ["2026-12-16": ["08:10 done"]])
    func value(_ text: String) throws -> FormulaValue {
      formulas.evaluate(try Expression.parse(text, units: .builtIn), at: .now)
    }
    #expect(try value("slot_state(@self, today(), 1)") == .text("onTime"))
    #expect(try value("slot_state(@other, today(), 1)") == .uncertain)
    #expect(try value("slot_state(@self, today(), 1.5)") == .null)
    #expect(try value("slot_state(@self, today(), 0)") == .null)
    #expect(try value("slot_time(@self, null, 1)") == .null)
    #expect(try value("slot_state(@self, 'monday', 1)") == .null)
    #expect(try value("slot_state(@self, today(), 'first')") == .uncertain)
  }

  @Test func aDuePredicateReadingItsOwnSlotsIsUncertain() throws {
    let formulas = try Self.formulas(
      """
      value: {kind: check}
      schedule:
        - {from: 2026-12-01, due: "slot_state(@self, d, 1) == 'missed'", at: ["08:00"], window_minutes: 30}
      """)
    #expect(formulas.slots(on: Fixture.today) == nil && formulas.due() == nil)
  }

  @Test func judgesADuePredicateOnlyWithItsFormulas() throws {
    let keys = """
      value: {kind: check}
      schedule:
        - {from: 2026-12-01, due: "mod(days_between(date('2026-12-01'), d), 2) == 0"}
      streak: {enabled: true}
      """
    let formulas = try Self.formulas(keys, ["2026-12-15": ["08:00 done"]])
    #expect(formulas.history.streak() == nil)
    let streak = try #require(formulas.streak())
    #expect(streak.current == 1 && !streak.interval)
    #expect(streak.units.first { $0.first == Fixture.today }?.state == .notDue)
  }

  @Test func leavesOutStreaksItCannotSplitIntoDays() throws {
    let hours = try Self.formulas(
      "value: {kind: check}\nschedule:\n  - {from: 2026-12-01, after_last: \"3h\"}\n"
        + "streak: {enabled: true}", ["2026-12-16": ["08:00 done"]])
    #expect(hours.streak() == nil)
    let paused = try Self.formulas(
      "value: {kind: check}\nschedule:\n"
        + "  - {from: 2026-12-01, after_last_days: 2, paused: [[2026-12-05, 2026-12-08]]}\n"
        + "streak: {enabled: true}")
    #expect(paused.streak() == nil)
    #expect(try #require(paused.due()).isEmpty == false)
  }

  @Test func readsFreezesAndLeavesOutEarnedOnes() throws {
    let counted = try #require(
      try Fixture.rules("streak: {enabled: true, freezes: {count: 2, per: month}}").streak)
    #expect(counted.supported && counted.freezes == .init(count: 2, per: .month))
    let earned = try #require(
      try Fixture.rules("streak: {enabled: true, freezes: {earned_every: 7}}").streak)
    #expect(!earned.supported && earned.freezes == nil)
    let formulas = try Self.formulas(
      "value: {kind: check}\nstreak: {enabled: true, freezes: {earned_every: 7}}",
      ["2026-12-15": ["08:00 done"]])
    #expect(formulas.streak() == nil)
  }

  @Test func freezesALateInterval() throws {
    let days = ["2026-12-01", "2026-12-03", "2026-12-08", "2026-12-10", "2026-12-12", "2026-12-14"]
    let formulas = try Self.formulas(
      "value: {kind: check}\nschedule:\n  - {from: 2026-12-01, after_last_days: 2}\n"
        + "streak: {enabled: true, freezes: {count: 1, per: week}}",
      Dictionary(uniqueKeysWithValues: (days + ["2026-12-16"]).map { ($0, ["08:00 done"]) }))
    let streak = try #require(formulas.streak())
    #expect(streak.interval && streak.current == 6 && streak.runs.count == 1)
    #expect(
      streak.units.map(\.state) == [.satisfied, .satisfied, .frozen]
        + Array(repeating: .satisfied, count: 4))
  }

  @Test func givesNoRowsWithoutASchedulePausedOrPartitioned() throws {
    #expect(try Self.formulas("value: {kind: check}").due() == [])
    let paused = try Self.formulas(
      "value: {kind: check}\nschedule:\n"
        + "  - {from: 2026-12-01, after_last_days: 2, paused: [[2026-12-14, 2026-12-20]]}")
    #expect(paused.due() == [])
    let partitioned = try Self.formulas(
      "value: {kind: check}\nfields:\n  side: {kind: choice, options: [left, right]}\n"
        + "partition_by: side\nschedule:\n  - {from: 2026-12-01, daily: true}")
    #expect(partitioned.due() == nil)
  }

  @Test func asksAQuotaOnlyForItsDaysLeft() throws {
    // The 17th to the 31st are paused, so a quota of 20 asks for the 16 days left.
    let keys = """
      value: {kind: check}
      schedule:
        - {from: 2026-12-01, count: 20, per: month, paused: [[2026-12-17, 2026-12-31]]}
      """
    let days = Dictionary(
      uniqueKeysWithValues: (1...16).map {
        ("2026-12-\(String(format: "%02d", $0))", ["08:00 done"])
      })
    let short = try Self.formulas(keys, days.filter { $0.key != "2026-12-16" })
    #expect(short.due() == [DueRow(unit: try #require(Day("2026-12-01")), state: .due)])
    let met = try Self.formulas(keys, days)
    let row = try #require(met.due()?.first)
    #expect(row.state == .done && row.entry == DueRow.Place(day: Fixture.today, index: 0))
  }
}
