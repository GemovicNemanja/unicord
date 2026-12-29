import Testing
import UnicordFormat

@testable import UnicordEngine

/// What the evaluator gives beyond the engine cases: a day metric's series breaks at a gap, a
/// match without a time is uncertain rather than guessed, and a day goal counts the days it met
/// this week.
@Suite struct FormulaTests {
  static func formulas(_ keys: String, _ days: [String: [String]], today: String) throws -> Formulas
  {
    let rules = try TodayNumbersTests.rules(keys)
    let day = try #require(Day(today))
    let history = History(
      rules: rules, readings: try TodayNumbersTests.readings(days, rules), today: day)
    let boundary = TodayNumbersTests.boundary
    return Formulas(
      history: history, boundary: boundary, now: boundary.window(of: day).end)
  }

  @Test func aTrendBreaksAtADayWithoutAValue() throws {
    let formulas = try Self.formulas(
      "value: {kind: quantity, dimension: mass, unit: kg}\nmetrics:\n  trend: {level: day, formula: \"ema(value, alpha: 0.5)\"}",
      ["2026-12-14": ["09:00 80"], "2026-12-16": ["09:00 82"]], today: "2026-12-16")
    let series = formulas.series("trend", from: Day("2026-12-14")!, through: Day("2026-12-16")!)
    #expect(series.map(\.1) == [.number(80, unit: "kg"), .null, .number(81, unit: "kg")])
    // A function not computed here and an unknown metric are uncertain.
    #expect(formulas.metric("absent") == .uncertain)
    let call = try Expression.parse("percentile(value, 50)")
    #expect(formulas.evaluate(call, at: .now) == .uncertain)
  }

  @Test func aMatchWithoutATimeIsUncertain() throws {
    let formulas = try Self.formulas(
      "value: {kind: check}", ["2026-12-15": ["08:00 done"], "2026-12-16": ["done"]],
      today: "2026-12-16")
    #expect(formulas.evaluate(try Expression.parse("since(value == true)"), at: .now) == .uncertain)
    let earlier = try Expression.parse("since(value == true)")
    #expect(formulas.evaluate(earlier, at: .day(Day("2026-12-15")!)) != .uncertain)
  }

  @Test func aDayGoalCountsTheDaysItMetThisWeek() throws {
    let rules = try TodayNumbersTests.rules(
      "value: {kind: count}\ngoals:\n  daily: [{from: 2026-12-01, period: day, at_least: 2}]")
    let history = History(
      rules: rules,
      readings: try TodayNumbersTests.readings(
        ["2026-12-14": ["09:00 3"], "2026-12-15": ["09:00 1"], "2026-12-16": ["09:00 2"]], rules),
      today: try #require(Day("2026-12-16")))
    let goal = try #require(rules.goals.first)
    // Monday met, Tuesday missed, and today met so far.
    #expect(history.daysMet(goal)?.met == 2 && history.daysMet(goal)?.judged == 3)
    let weekly = try TodayNumbersTests.rules(
      "value: {kind: count}\ngoals:\n  weekly: [{from: 2026-12-01, period: week, at_least: 2}]")
    let week = History(rules: weekly, readings: [:], today: try #require(Day("2026-12-16")))
    #expect(week.daysMet(try #require(weekly.goals.first)) == nil)
  }
}
