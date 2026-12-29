import Testing
import UnicordFormat

@testable import UnicordEngine

/// What the history functions give beyond the engine cases: an empty limit's closed days are 0,
/// what a reducer does not read is uncertain, the edges of `date_of`, `between` and `datetime`,
/// and a tapering limit whose start does not convert.
@Suite struct HistoryFunctionTests {
  static func value(_ formula: String, _ formulas: Formulas, at level: Formulas.Level) throws
    -> FormulaValue
  {
    formulas.evaluate(try Expression.parse(formula), at: level)
  }

  @Test func aLimitsReducerOfNothingIsZeroOnceADayCloses() throws {
    let formulas = try FormulaTests.formulas(
      "value: {kind: count}\npolarity: limit", [:], today: "2026-12-16")
    let week = try #require(DaySpan(first: Day("2026-12-07")!, last: Day("2026-12-13")!))
    for reducer in ["sum", "last", "median"] {
      #expect(
        try Self.value("\(reducer)(value)", formulas, at: .period(week)) == .number(0, unit: nil))
    }
    #expect(try Self.value("share(value > 0)", formulas, at: .period(week)) == .null)
    // Today is never filled, so a scope of today alone has nothing.
    #expect(try Self.value("sum(value)", formulas, at: .day(Day("2026-12-16")!)) == .null)
    #expect(try Self.value("count(value)", formulas, at: .now) == .number(0, unit: nil))
  }

  @Test func aReducerReadsNeitherAnotherTrackerNorANestedReducer() throws {
    let formulas = try FormulaTests.formulas(
      "value: {kind: quantity, unit: mL}\nfields:\n  done: {kind: check}",
      ["2026-12-15": ["09:00 250 mL", "10:00 0.5 L done=true"]], today: "2026-12-16")
    #expect(try Self.value("sum(value)", formulas, at: .now) == .number(750, unit: "mL"))
    #expect(try Self.value("count(done)", formulas, at: .now) == .number(1, unit: nil))
    for formula in [
      "sum(@other)", "sum(count(value))", "count(each(entries)[value > 1])", "share(value)",
      "sum(done)", "count(value, 7)", "eta(@other, 1, 7)",
    ] {
      #expect(try Self.value(formula, formulas, at: .now) == .uncertain, "\(formula)")
    }
  }

  @Test func datesAndBoundsAtTheirEdges() throws {
    let formulas = try FormulaTests.formulas("value: {kind: count}", [:], today: "2026-12-16")
    let cases: [(String, FormulaValue)] = [
      ("date_of(2026, 14, 31)", .date(Day("2027-02-28")!)),
      ("date_of(2026, 2, 0)", .null),
      ("date_of(2026, 2.5, 1)", .uncertain),
      ("between(null, 1, 2)", .null),
      ("between(3, 1, 2)", .bool(false)),
      ("between('b', 'a', 'c')", .bool(true)),
      ("datetime(null, clock('09:00'))", .null),
      ("datetime(date('2026-12-15'), 9)", .uncertain),
      ("count_since(value, null)", .null),
      ("sum_since(value, 3)", .uncertain),
    ]
    for (formula, expected) in cases {
      #expect(try Self.value(formula, formulas, at: .now) == expected, "\(formula)")
    }
  }

  @Test func anEtaPastTheLastWritableDateIsNull() throws {
    let formulas = try FormulaTests.formulas(
      "value: {kind: quantity, dimension: dimensionless}\naggregate: last",
      ["2026-12-09": ["09:00 50"], "2026-12-16": ["09:00 50.0000001"]], today: "2026-12-16")
    #expect(try Self.value("eta(value, 1000000, 7)", formulas, at: .now) == .null)
    #expect(try Self.value("eta(value, 50.00001, 7)", formulas, at: .now) != .null)
  }

  @Test func aTaperWhoseStartDoesNotConvertIsUncertain() throws {
    let rules = try TodayNumbersTests.rules(
      """
      value: {kind: quantity, unit: mg}
      polarity: limit
      goals:
        limit: [{from: 2026-12-01, period: day, at_most: "0 mg", by: 2026-12-20, start_value: "3 km"}]
      """)
    let history = History(rules: rules, readings: [:], today: try #require(Day("2026-12-16")))
    let goal = try #require(rules.goals.first)
    let day = try #require(Day("2026-12-10"))
    #expect(history.periods(of: goal, from: day, through: day).map(\.state) == [.uncertain])
    // A taper without its start is judged by its target; a start written as an expression is not
    // computed here.
    let unwritten = try TodayNumbersTests.rules(
      "value: {kind: count}\ngoals:\n  limit: [{from: 2026-12-01, at_most: 2, by: 2026-12-20}]")
    #expect(unwritten.goals.first?.versions.first?.tapers == false)
    let expression = try TodayNumbersTests.rules(
      "value: {kind: count}\ngoals:\n  limit: [{from: 2026-12-01, at_most: 0, by: 2026-12-20, "
        + "start_value: \"= 1 + 1\"}]")
    #expect(expression.goals.first?.versions.first?.unsupported == true)
  }
}
