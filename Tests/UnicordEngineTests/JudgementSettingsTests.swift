import Testing
import UnicordFormat

@testable import UnicordEngine

/// The tests the settings catalogue names for the `judgement.*` keys the engine reads: each value
/// changes what the engine judges, as `spec/engine/defaults.md` states.
@Suite struct JudgementSettingsTests {
  static func history(
    _ keys: String, _ days: [String: [String]], today: String, settings: JudgementSettings
  ) throws -> History {
    let rules = try TodayNumbersTests.rules(keys)
    return History(
      rules: rules, readings: try TodayNumbersTests.readings(days, rules),
      today: try #require(Day(today)), settings: settings)
  }

  @Test func judgementFirstPartialPeriodIsHonoured() throws {
    let keys = """
      value: {kind: check}
      goals:
        weekly: [{from: 2026-12-03, period: week, measure: entries, at_least: 3}]
      """
    let days = ["2026-12-03": ["done"], "2026-12-04": ["done"]]
    for (value, state) in [
      (JudgementSettings.FirstPartialPeriod.notJudged, JudgedPeriod.State.notJudged),
      (.judged, .missed),
    ] {
      let history = try Self.history(
        keys, days, today: "2026-12-16", settings: JudgementSettings(firstPartialPeriod: value))
      let goal = try #require(history.rules.goals.first)
      let first = history.periods(of: goal, from: Day("2026-12-01")!, through: Day("2026-12-06")!)
      #expect(first.map(\.state) == [state] && first.first?.value == 2)
    }
  }

  @Test func judgementProrateExcusedIsHonoured() throws {
    let keys = """
      value: {kind: check}
      goals:
        weekly: [{from: 2026-11-01, period: week, measure: days, at_least: 5}]
      """
    let days = [
      "2026-12-07": ["done"], "2026-12-08": ["excused"], "2026-12-09": ["excused"],
      "2026-12-10": ["done"], "2026-12-11": ["done"], "2026-12-12": ["done"],
    ]
    for (value, target, state) in [
      (JudgementSettings.ProrateExcused.atLeast, 4.0, JudgedPeriod.State.met), (.none, 5, .missed),
    ] {
      let history = try Self.history(
        keys, days, today: "2026-12-16", settings: JudgementSettings(prorateExcused: value))
      let goal = try #require(history.rules.goals.first)
      let week = try #require(
        history.periods(of: goal, from: Day("2026-12-07")!, through: Day("2026-12-07")!).first)
      #expect(week.comparator == .atLeast(target) && week.state == state && week.value == 4)
    }
  }

  @Test func judgementBackfillsInStreaksIsHonoured() throws {
    let keys = "value: {kind: check}\nstreak: {enabled: true}"
    let days = ["2026-12-13": ["done"], "2026-12-14": ["done"], "2026-12-15": ["done"]]
    for (value, current, later) in [
      (JudgementSettings.Backfills.countMarked, 3, ["2026-12-14"]), (.ignore, 1, []),
    ] {
      var history = try Self.history(
        keys, days, today: "2026-12-16", settings: JudgementSettings(backfillsInStreaks: value))
      history.readings[Day("2026-12-14")!]?[0].backfill = true
      history.rules.created = Day("2026-12-13")
      let streak = try #require(history.streak())
      #expect(streak.current == current)
      #expect(streak.units.filter(\.addedLater).map(\.first.description) == later)
    }
  }
}
