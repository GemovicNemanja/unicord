import Testing
import UnicordFormat

@testable import UnicordEngine

/// What checklists give beyond the engine cases (spec/engine/checklists.md): what a union and
/// `share_of_options` leave uncertain, a goal on a metric without the clock, partial credit on any
/// goal, and how a partial day counts in a week and in a panel's summary.
@Suite struct ChecklistTests {
  static let list = """
    value: {kind: choice, multiple: true, options: [plan, write, review, send]}
    metrics:
      done_share: {level: day, formula: "share_of_options(value)"}
    goals:
      every: [{from: 2026-12-01, period: day, field: done_share, at_least: 1, partial_credit: true}]
    """

  static let days = [
    "2026-12-14": ["07:30 plan,write,review,send"], "2026-12-15": ["07:30 plan,write"],
    "2026-12-16": ["07:30 plan"],
  ]

  static func value(_ formula: String, _ formulas: Formulas, at level: Formulas.Level) throws
    -> FormulaValue
  {
    formulas.evaluate(try Expression.parse(formula), at: level)
  }

  @Test func whatAUnionAndItsShareLeaveUncertain() throws {
    let formulas = try FormulaTests.formulas(Self.list, Self.days, today: "2026-12-16")
    // Over the lifetime, as of now, every entry so far holds every option.
    #expect(try Self.value("share_of_options(value)", formulas, at: .now) == .number(1, unit: nil))
    for formula in ["value", "share_of_options(done_share)", "share_of_options(value, 2)"] {
      #expect(try Self.value(formula, formulas, at: .now) == .uncertain, "\(formula)")
    }
    // On one entry the share is uncertain, and the options are the entry's own.
    let entry = try #require(formulas.history.readings[Day("2026-12-15")!]?.first)
    let scope = Formulas.Scope(level: .day(entry.day), depth: 0, entry: entry)
    #expect(formulas.evaluate(try Expression.parse("share_of_options(value)"), scope) == .uncertain)
    #expect(formulas.evaluate(.name("value"), scope) == .list([.text("plan"), .text("write")]))
    // The file's own option set is read; one only the registry holds is not seen here.
    let own = try FormulaTests.formulas(
      "option_sets: {steps: [plan, write, review, send]}\nfields:\n  parts: {kind: choice, multiple: true, options: $steps}",
      ["2026-12-15": ["07:30 parts=plan,write"]], today: "2026-12-16")
    let day = Formulas.Level.day(Day("2026-12-15")!)
    #expect(try Self.value("share_of_options(parts)", own, at: day) == .number(0.5, unit: nil))
    let text = """
      ---
      unicord: 1
      type: tracker
      id: "708ee581-1e7b-47b7-b667-118d25a330b9"
      name: t
      created: 2026-12-01
      fields:
        parts: {kind: choice, multiple: true, options: $steps}
      ---

      """
    let loaded = FileLoader.load(
      Array(text.utf8), file: "trackers/t.md", registrySets: ["steps": ["plan", "write"]])
    let rules = TrackerRules(try #require(loaded.frontmatter))
    let shared = Formulas(
      history: History(
        rules: rules,
        readings: try TodayNumbersTests.readings(
          ["2026-12-15": ["07:30 parts=plan,write"]], rules), today: TodayNumbersTests.today),
      boundary: TodayNumbersTests.boundary,
      now: TodayNumbersTests.boundary.window(of: TodayNumbersTests.today).end)
    #expect(try Self.value("share_of_options(parts)", shared, at: day) == .uncertain)
    #expect(try Self.value("parts", shared, at: day) == .list([.text("plan"), .text("write")]))
    // A choice of one option reads no list, though its share is still the union's.
    let single = try FormulaTests.formulas(
      "value: {kind: choice, options: [plan, write]}", ["2026-12-15": ["07:30 plan"]],
      today: "2026-12-16")
    #expect(try Self.value("value", single, at: day) == .uncertain)
    #expect(try Self.value("share_of_options(value)", single, at: day) == .number(0.5, unit: nil))
  }

  @Test func aGoalOnAMetricNeedsTheClock() throws {
    let rules = try TodayNumbersTests.rules(Self.list)
    let readings = try TodayNumbersTests.readings(Self.days, rules)
    let goal = try #require(rules.goals.first)
    let range = (Day("2026-12-14")!, Day("2026-12-16")!)
    let alone = History(rules: rules, readings: readings, today: TodayNumbersTests.today)
    #expect(
      alone.periods(of: goal, from: range.0, through: range.1).allSatisfy {
        $0.state == .uncertain
      })
    let history = History(
      rules: rules, readings: readings, today: TodayNumbersTests.today,
      boundary: TodayNumbersTests.boundary, now: Instant(milliseconds: 1_765_900_000_000))
    let periods = history.periods(of: goal, from: range.0, through: range.1)
    #expect(periods.map(\.state) == [.met, .partial, .open])
    #expect(periods.map(\.credit) == [1, 0.5, 0.25])
    // A partial day is judged and not met.
    #expect(history.daysMet(goal)?.met == 1 && history.daysMet(goal)?.judged == 2)
  }

  @Test func todaysGoalOnAMetricTakesTheClockItIsGiven() throws {
    let rules = try TodayNumbersTests.rules(Self.list)
    let readings = try TodayNumbersTests.readings(Self.days, rules)
    let today = TodayNumbersTests.today
    #expect(
      TodayNumbers.goals(rules: rules, readings: readings, today: today).map(\.state)
        == [.uncertain])
    let standings = TodayNumbers.goals(
      rules: rules, readings: readings, today: today, boundary: TodayNumbersTests.boundary,
      now: TodayNumbersTests.boundary.window(of: today).end)
    // Today holds one of the four options so far: open, at a quarter of the goal.
    #expect(standings.map(\.state) == [.open])
    #expect(standings.first?.value == 0.25 && standings.first?.comparator == .atLeast(1))
  }

  @Test func partialCreditOnAnyGoal() throws {
    let rules = try TodayNumbersTests.rules(
      "timing: session\nprimary: dur\ngoals:\n  daily: [{from: 2026-12-01, period: day, field: dur, at_least: \"10m\", partial_credit: true}]"
    )
    let history = History(
      rules: rules,
      readings: try TodayNumbersTests.readings(
        ["2026-12-14": ["07:00..07:05"], "2026-12-15": ["07:00..07:10"]], rules),
      today: TodayNumbersTests.today)
    let goal = try #require(rules.goals.first)
    let periods = history.periods(
      of: goal, from: Day("2026-12-13")!, through: TodayNumbersTests.today)
    // A day without a value earns nothing and stays missed; today is open.
    #expect(periods.map(\.state) == [.missed, .partial, .met, .open])
    #expect(periods[1].credit == 0.5)
    #expect(
      TodayNumbers.goals(rules: rules, readings: history.readings, today: history.today)
        .first?.state == .open)
  }

  @Test func aPanelSummaryJudgesAPartialDay() throws {
    let result = try PanelTests.result(
      Self.list, Self.days,
      panel: "{tracker: t, chart: bars, period: {rolling: \"3d\"}, bucket: day, goal: every}")
    #expect(result.cells.map(\.goal) == [.met, .partial, .open])
    #expect(result.summary.met == 1 && result.summary.judged == 2)
  }
}
