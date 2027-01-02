import Testing
import UnicordFormat

@testable import UnicordEngine

/// Panels computed over a tracker's history (spec/engine/panels.md): spans, buckets with their
/// gaps and coverage, goal judgement and lines, marks, trends, comparisons, groups and summaries.
@Suite struct PanelTests {
  static let today = TodayNumbersTests.today

  /// The panels of a dashboard whose frontmatter writes `panels` after its header.
  static func panels(_ panels: String, period: String? = nil) throws -> (Value?, [Value]) {
    let text = """
      ---
      unicord: 1
      type: dashboard
      id: "4f1c2a3b-5d6e-4f70-8192-a3b4c5d6e7f8"
      name: d
      \(period.map { "period: \($0)\n" } ?? "")panels:
      \(panels)
      ---

      """
    let loaded = FileLoader.load(Array(text.utf8), file: "dashboards/d.md")
    #expect(loaded.diagnostics.filter { $0.severity == .error }.isEmpty, "\(loaded.diagnostics)")
    let frontmatter = try #require(loaded.frontmatter)
    return (frontmatter["period"], frontmatter["panels"]?.items ?? [])
  }

  /// One panel computed over lines written under day headings, as of the 16th at noon.
  static func result(
    _ keys: String, _ days: [String: [String]], panel: String, period: String? = nil
  ) throws -> PanelResult {
    let rules = try TodayNumbersTests.rules(keys)
    let readings = try TodayNumbersTests.readings(days, rules)
    let (dashboardPeriod, panels) = try Self.panels("  - " + panel, period: period)
    let history = History(rules: rules, readings: readings, today: today)
    let formulas = Formulas(
      history: history, boundary: TodayNumbersTests.boundary,
      now: Instant(milliseconds: 1_765_882_800_000))
    let written = try #require(panels.first)
    return formulas.panel(Panel(written, dashboardPeriod: dashboardPeriod, rules: rules))
  }

  static let water = """
    value: {kind: quantity, dimension: volume, unit: mL}
    goals:
      daily: [{from: 2026-12-01, period: day, at_least: 2000}]
    view: {chart: bars, period: month}
    """

  @Test func barsKeepGapsAndJudgeEachDay() throws {
    let result = try Self.result(
      Self.water,
      [
        "2026-12-10": ["08:00 2500"], "2026-12-11": ["08:00 1500"], "2026-12-13": ["08:00 2000"],
        "2026-12-14": ["08:00 2200"], "2026-12-15": ["08:00 900"], "2026-12-16": ["08:00 750"],
      ],
      panel: "{tracker: t, chart: bars, period: {rolling: \"7d\"}, bucket: day, goal: daily}")
    #expect(result.span == DaySpan(first: Day("2026-12-10")!, last: Self.today))
    #expect(result.cells.map(\.bucket.value) == [2500, 1500, nil, 2000, 2200, 900, 750])
    #expect(result.cells.map(\.goal) == [.met, .missed, .missed, .met, .met, .missed, .open])
    #expect(result.cells.last?.bucket.state == .open)
    #expect(result.line == .atLeast(2000) && result.goal?.value == 750)
    // The 12th has no entry: it is no zero, and it is out of the mean.
    let summary = result.summary
    #expect(summary.closed == 6 && summary.withData == 5 && summary.mean == 1820)
    #expect(summary.met == 3 && summary.judged == 6 && summary.highest == 2500)
    #expect(result.whole.daysWithData == 6 && result.whole.days == 7)
  }

  @Test func aGoalOnThePrimaryDurationDrawsItsLine() throws {
    let result = try Self.result(
      """
      timing: session
      primary: dur
      goals:
        nightly: [{from: 2026-12-01, period: day, field: dur, at_least: "8h"}]
      """, ["2026-12-15": ["08:00..15:00"]],
      panel: "{tracker: t, chart: bars, period: {rolling: \"3d\"}, bucket: day, goal: nightly}")
    #expect(result.line != nil && result.cells.map(\.goal).contains(.missed))
  }

  @Test func aViewsTrendFollowsOnlyPanelsOfThePrimary() throws {
    let keys = """
      value: {kind: quantity, dimension: volume, unit: mL}
      fields:
        rating: {kind: scale, min: 1, max: 5}
      view: {chart: line, trend: "sma:3"}
      """
    let primary = try Self.result(
      keys, ["2026-12-15": ["08:00 500 rating=3"]],
      panel: "{tracker: t, chart: line, period: {rolling: \"3d\"}, bucket: day}")
    let field = try Self.result(
      keys, ["2026-12-15": ["08:00 500 rating=3"]],
      panel: "{tracker: t, chart: line, period: {rolling: \"3d\"}, bucket: day, field: rating}")
    #expect(primary.panel.trend != nil && field.panel.trend == nil)
  }

  @Test func aLimitCountsClosedEmptyDaysAsZeroButNeverToday() throws {
    let result = try Self.result(
      """
      value: {kind: count}
      polarity: limit
      goals:
        limit: [{from: 2026-12-01, period: day, at_most: 2}]
      """, ["2026-12-14": ["10:00 3"]],
      panel: "{tracker: t, chart: bars, period: {rolling: \"3d\"}, goal: limit}")
    #expect(result.panel.bucket == .day)
    #expect(result.cells.map(\.bucket.value) == [3, 0, nil])
    #expect(result.cells.map(\.goal) == [.missed, .met, .open] && result.line == .atMost(2))
    #expect(result.cells.map(\.bucket.daysWithData) == [1, 0, 0])
    // Days before the tracker was made stay gaps, never a limit's zero.
    let earlier = try Self.result(
      """
      value: {kind: count}
      polarity: limit
      goals:
        limit: [{from: 2026-12-01, period: day, at_most: 2}]
      """, ["2026-12-14": ["10:00 3"]],
      panel: "{tracker: t, chart: bars, period: {rolling: \"20d\"}, bucket: day, goal: limit}")
    #expect(earlier.cells.prefix(4).allSatisfy { $0.bucket.value == nil })
    #expect(earlier.cells.dropFirst(4).first?.bucket.value == 0)
  }

  @Test func daysAreMarkedByTheirStatus() throws {
    let result = try Self.result(
      "value: {kind: check}",
      [
        "2026-12-14": ["done"], "2026-12-15": ["skipped"], "2026-12-13": ["false"],
        "2026-12-16": ["partial"],
      ], panel: "{tracker: t, chart: strip, period: week, bucket: day}")
    #expect(result.cells.count == 7 && result.cells.first?.bucket.first == Day("2026-12-14"))
    #expect(result.cells.map(\.mark) == ["done", "skipped", "partial", nil, nil, nil, nil])
    #expect(result.cells.suffix(4).allSatisfy { $0.bucket.state == .future })
    let marks = try Self.result(
      "value: {kind: check}", ["2026-12-13": ["false"]],
      panel: "{tracker: t, chart: heatmap, period: {rolling: \"4d\"}, bucket: day}")
    #expect(marks.cells.map(\.mark) == ["missed", nil, nil, nil])
  }

  @Test func distinctDaysCountTheDaysAFilterKeeps() throws {
    let result = try Self.result(
      "value: {kind: check}",
      ["2026-12-14": ["done"], "2026-12-15": ["false"], "2026-12-16": ["true", "true"]],
      panel:
        "{tracker: t, chart: number, period: {rolling: \"30d\"}, stat: distinct_days, where: \"value == true\"}"
    )
    #expect(result.cells.count == 1 && result.whole.value == 2)
    #expect(result.whole.daysWithData == 2)
  }

  @Test func aFilterOrdersANumberAgainstALiteral() throws {
    let keys = """
      value: {kind: count, unit: steps}
      units:
        steps: {dimension: count, label: steps}
      fields:
        distance: {kind: quantity, dimension: length, unit: km}
        active: {kind: duration}
      aggregate: max
      """
    let days = [
      "2026-12-14": ["09:00 3000", "21:00 8000 distance=6.1 active=50m"],
      "2026-12-15": ["21:00 7999 distance=\"4 mi\" active=20m"], "2026-12-16": ["21:00 9000"],
    ]
    func whole(_ predicate: String) throws -> Double? {
      try Self.result(
        keys, days,
        panel:
          "{tracker: t, chart: number, period: {rolling: \"7d\"}, stat: distinct_days, where: \"\(predicate)\"}"
      ).whole.value
    }
    // The days with a reading at 8000 or more: the 14th's later one, and the 16th's.
    #expect(try whole("value >= 8000") == 2)
    #expect(try whole("value >= 8000 steps") == 2)
    #expect(try whole("value > 8000") == 1)
    #expect(try whole("value < 8000") == 2)
    #expect(try whole("value <= 3000") == 1)
    // A literal in another unit converts: 4 mi is 6.44 km. An entry without the field meets none.
    #expect(try whole("distance >= 6 km") == 2)
    #expect(try whole("distance < 6000 m") == nil)
    #expect(try whole("active >= 30m") == 1)
    // A unit that does not convert to the path's meets no comparison.
    #expect(try whole("distance >= 6 kg") == nil)
    // A path whose number this reader does not read leaves the panel uncomputed.
    let rules = try TodayNumbersTests.rules(keys)
    let (_, panels) = try Self.panels(
      "  - {tracker: t, chart: number, where: \"other > 2\"}\n  - {tracker: t, chart: number, where: \"value > 2\"}"
    )
    #expect(Panel(panels[0], dashboardPeriod: nil, rules: rules).unsupported)
    #expect(!Panel(panels[1], dashboardPeriod: nil, rules: rules).unsupported)
  }

  @Test func groupsSplitBucketsLargestFirst() throws {
    let result = try Self.result(
      """
      value: {kind: duration}
      fields:
        activity: {kind: choice, options: [walk, run, gym], open: true}
      """,
      [
        "2026-12-08": ["07:00 30m activity=walk", "18:00 20m activity=run"],
        "2026-12-15": ["07:00 40m activity=run"], "2026-12-16": ["07:00 15m"],
      ],
      panel:
        "{tracker: t, chart: bars, period: {rolling: \"14d\"}, bucket: week, group_by: activity}")
    // The 3rd starts the span in a week that has no entry.
    #expect(result.cells.map(\.bucket.value) == [nil, 3000, 3300])
    #expect(result.groups.map(\.name) == ["run", "walk", Formulas.noGroup])
    #expect(
      result.groups.map(\.values) == [[nil, 1200, 2400], [nil, 1800, nil], [nil, nil, 900]])
  }

  @Test func trendsAverageWhenHalfTheWindowHoldsValues() throws {
    let days = (1...6).reduce(into: [String: [String]]()) { days, offset in
      days[Self.today.adding(days: -offset).description] = ["08:00 \(offset * 10)"]
    }
    let result = try Self.result(
      "value: {kind: count}", days,
      panel: "{tracker: t, chart: bars, period: {rolling: \"7d\"}, bucket: day, trend: \"sma:4\"}")
    #expect(result.trend == [nil, 55, 50, 45, 35, 25, nil])
    let ema = try Self.result(
      "value: {kind: count}", days,
      panel: "{tracker: t, chart: line, period: {rolling: \"3d\"}, trend: \"ema:3\"}")
    #expect(ema.trend == [20, 15, nil])
  }

  @Test func aMetricTrendFollowsTheDayMetric() throws {
    let result = try Self.result(
      """
      value: {kind: quantity, dimension: mass, unit: kg}
      metrics:
        trend: {level: day, formula: "ema(value, alpha: 0.5)"}
      """, ["2026-12-14": ["07:00 80"], "2026-12-16": ["07:00 82"]],
      panel: "{tracker: t, chart: line, period: {rolling: \"3d\"}, trend: trend}")
    #expect(result.cells.map(\.bucket.value) == [80, nil, 82])
    #expect(result.trend.first == 80 && result.trend.last == 81)
  }

  @Test func comparisonsMatchTheElapsedSpan() throws {
    let result = try Self.result(
      "value: {kind: count}",
      ["2025-12-02": ["09:00 4"], "2025-12-20": ["09:00 9"], "2026-12-03": ["09:00 6"]],
      panel:
        "{tracker: t, chart: bars, period: month, bucket: month, compare: same_period_last_year}")
    // December so far against 1-16 December last year: the 20th is not yet like for like.
    #expect(result.cells.map(\.bucket.value) == [6] && result.compare == [4])
  }

  @Test func numbersReadMetricsAndStreaks() throws {
    let keys = """
      value: {kind: check}
      metrics:
        since: {level: now, formula: "days_since(value == true)"}
      streak: {enabled: true}
      """
    let days = ["2026-12-14": ["true"], "2026-12-15": ["true"]]
    let metric = try Self.result(
      keys, days, panel: "{tracker: t, chart: number, period: day, field: since}")
    #expect(metric.metric == .number(1, unit: nil))
    let streak = try Self.result(
      keys, days, panel: "{tracker: t, chart: number, period: lifetime, stat: streak}")
    #expect(streak.streak?.current == 2 && streak.metric == nil)
  }

  /// The formulas of a tracker over lines written under day headings, as of the 16th at noon.
  static func formulas(_ keys: String, _ days: [String: [String]]) throws -> Formulas {
    let rules = try TodayNumbersTests.rules(keys)
    let history = History(
      rules: rules, readings: try TodayNumbersTests.readings(days, rules), today: today)
    return Formulas(
      history: history, boundary: TodayNumbersTests.boundary,
      now: Instant(milliseconds: 1_765_882_800_000))
  }

  // Each series reads its own tracker over the panel's days: its `where` with the panel's, which
  // every series meets, its own trend and the panel's comparison; the goal's judgement and line
  // belong to the series it judges.
  @Test func seriesReadTheirOwnTrackers() throws {
    let main = try Self.formulas(
      """
      value: {kind: count}
      fields:
        kind: {kind: choice, options: [a, b]}
        late: {kind: check, default: false}
        size: {kind: count}
      goals:
        daily: [{from: 2026-12-01, period: day, at_least: 3}]
      """,
      [
        "2026-12-08": ["09:00 9 kind=a"], "2026-12-14": ["09:00 2 kind=a", "21:00 5 kind=b"],
        "2026-12-15": ["09:00 4 kind=a late=true"], "2026-12-16": ["09:00 1 kind=a"],
      ])
    let other = try Self.formulas(
      "value: {kind: duration}\nfields:\n  kind: {kind: choice, options: [a, b]}\n",
      ["2026-12-14": ["07:00 30m kind=a", "08:00 10m kind=b"], "2026-12-16": ["07:00 45m kind=a"]])
    let (_, panels) = try Self.panels(
      """
        - tracker: t
          chart: bars
          period: {rolling: "3d"}
          bucket: day
          where: "kind == 'a'"
          goal: daily
          compare: previous_period
          series: [{where: "not late", trend: "ema:2"}, {tracker: o, chart: line}]
        - {trackers: [t, o], chart: strip}
        - {tracker: t, series: [value, {tracker: o}], stat: streak}
        - {tracker: t, series: [{where: "kind > 1"}, value]}
        - {tracker: t, where: "size > 1", series: [value, {tracker: o}]}
      """)
    let trackers = ["t": main.history.rules, "o": other.history.rules]
    let panel = Panel(
      panels[0], dashboardPeriod: nil, rules: main.history.rules, trackers: trackers)
    #expect(panel.drawn && panel.goalSeries == 0 && panel.groupBy == nil)
    #expect(panel.series.map(\.axis) == [.left, .right])
    let result = main.panel(panel, trackers: ["o": other])
    #expect(result.cells.isEmpty && result.series.count == 2)
    let first = result.series[0]
    #expect(first.cells.map(\.bucket.value) == [2, nil, 1])
    // The goal judges the whole day, whatever the series keeps.
    #expect(first.cells.map(\.goal) == [.met, .met, .open] && result.line == .atLeast(3))
    #expect(first.trend == [2, nil, 2 + 2 / 3 * (1 - 2)] && first.compare.count == 3)
    let second = result.series[1]
    #expect(second.duration && second.cells.map(\.bucket.value) == [1800, nil, 2700])
    #expect(second.cells.allSatisfy { $0.goal == nil } && second.series.trend == nil)
    #expect(result.whole == first.whole)
    // Trackers draw series only on a line or bars, a series shows no streak, and a `where`,
    // its own or the panel's, must compare a number each series' tracker reads.
    for written in panels.dropFirst() {
      let unsupported = Panel(
        written, dashboardPeriod: nil, rules: main.history.rules, trackers: trackers)
      #expect(!unsupported.drawn && unsupported.problems.isEmpty)
    }
  }

  // A period whose days combine by a mean does not add up, so it has no pace.
  @Test func aPeriodOfMeanDaysHasNoPace() throws {
    let keys = """
      value: {kind: count}
      aggregate:
        value: {day: sum, period: PERIOD}
      goals:
        weekly: [{from: 2026-12-01, period: week, at_least: 7}]
      """
    let (_, panels) = try Self.panels("  - {tracker: t, chart: ring, goal: weekly, show: [pace]}")
    for (period, paced) in [("sum", true), ("mean", false)] {
      let formulas = try Self.formulas(
        keys.replacingOccurrences(of: "PERIOD", with: period), ["2026-12-16": ["09:00 2"]])
      let panel = Panel(panels[0], dashboardPeriod: nil, rules: formulas.history.rules)
      #expect((formulas.panel(panel).pace != nil) == paced)
    }
  }

  // A day's pace rises with the clock from the day start to the next, while a week's stays on
  // its days elapsed, today counted, all day.
  @Test func aDaysPaceMovesByTheClockAndAWeeksByTheDay() throws {
    let keys = """
      value: {kind: count}
      goals:
        daily: [{from: 2026-12-01, period: day, at_least: 24}]
        weekly: [{from: 2026-12-01, period: week, at_least: 70}]
      """
    let rules = try TodayNumbersTests.rules(keys)
    let history = History(
      rules: rules, readings: try TodayNumbersTests.readings(["2026-12-16": ["05:00 1"]], rules),
      today: Self.today)
    let boundary = TodayNumbersTests.boundary
    let window = boundary.window(of: Self.today)
    var shares: [Double] = []
    for hour in 0..<24 {
      let now = Instant(milliseconds: window.start.milliseconds + hour * 3_600_000)
      let formulas = Formulas(history: history, boundary: boundary, now: now)
      let (_, panels) = try Self.panels(
        """
          - {tracker: t, chart: ring, period: day, goal: daily, show: [pace]}
          - {tracker: t, chart: ring, period: week, goal: weekly, show: [pace]}
        """)
      let day = try #require(
        formulas.panel(Panel(panels[0], dashboardPeriod: nil, rules: rules)).pace)
      let week = try #require(
        formulas.panel(Panel(panels[1], dashboardPeriod: nil, rules: rules)).pace)
      #expect(day.expected == Double(hour) && day.elapsed == 1 && day.days == 1)
      #expect(day.difference == 1 - Double(hour))
      #expect(week.expected == 30 && week.share == 3.0 / 7)
      shares.append(day.share)
    }
    #expect(shares == shares.sorted() && shares.first == 0 && shares.last == 23.0 / 24)
  }

  @Test func resolutionFallsBackAndFlagsWhatItCannotDraw() throws {
    let rules = try TodayNumbersTests.rules(Self.water)
    let (period, panels) = try Self.panels(
      """
        - {tracker: t}
        - {tracker: t, chart: sankey}
        - {tracker: t, goal: weekly}
        - {tracker: t, field: missing}
        - {tracker: t, source: entries, columns: [{field: value, stat: sum}]}
        - {tracker: t, period: week, bucket: month}
        - {tracker: t, chart: line, field: notes.text}
      """, period: "week")
    let resolved = panels.map { Panel($0, dashboardPeriod: period, rules: rules) }
    #expect(resolved[0].chart == .bars && resolved[0].span == .period(.week) && resolved[0].drawn)
    #expect(resolved[0].bucket == .day)
    #expect(resolved[1].chart == .number && resolved[1].problems == ["chart_unsupported"])
    #expect(resolved[2].problems == ["panel_invalid"] && !resolved[2].drawn)
    #expect(resolved[3].problems == ["panel_invalid"])
    // A query is drawn as a table, its column named by its field.
    #expect(resolved[4].drawn && resolved[4].chart == .table && resolved[4].bucket == nil)
    #expect(resolved[4].query?.columns.map(\.id) == ["value"])
    #expect(resolved[5].problems == ["panel_invalid"])
    #expect(resolved[6].unsupported && resolved[6].problems.isEmpty)
    let level = try TodayNumbersTests.rules("value: {kind: scale, min: 1, max: 5}")
    #expect(Panel(panels[0], dashboardPeriod: nil, rules: level).chart == .line)
    #expect(Panel(panels[0], dashboardPeriod: nil, rules: level).span == .period(.month))
  }
}
