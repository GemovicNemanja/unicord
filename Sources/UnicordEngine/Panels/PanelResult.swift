import UnicordFormat

/// What a panel draws, computed (`spec/engine/panels.md`): its days, each bucket with its value,
/// coverage, goal judgement and mark, the whole span as one value, the goal of today's period,
/// the trend, comparison and groups it asks for, and the numbers its summary sentence states.
public struct PanelResult: Sendable, Equatable {
  /// One bar, point or cell.
  public struct Cell: Sendable, Equatable {
    public var bucket: SeriesBucket
    /// The goal's judgement of the bucket, when the goal judges periods of the bucket's length.
    public var goal: JudgedPeriod.State?
    /// For a day: `done`, `partial`, `excused`, `skipped`, `na`, `failed`, or `missed` for an
    /// entry that satisfies nothing; nil for a day without an entry.
    public var mark: String?
  }

  /// One group of a grouped panel: the value it holds, and its value in each bucket.
  public struct Group: Sendable, Equatable {
    public var name: String
    public var values: [Double?]
    /// The group's total over the span, which orders the groups.
    public var total: Double
  }

  /// The numbers a panel's summary sentence states, over its closed buckets from the tracker's
  /// start: how many have data, their mean, and how many the goal met of those it judged.
  public struct Summary: Sendable, Equatable {
    public var closed: Int
    public var withData: Int
    /// The mean of the closed buckets with a value; nil when none has one.
    public var mean: Double?
    public var met: Int
    public var judged: Int
    /// The highest closed bucket's value.
    public var highest: Double?
    /// The first and the last bucket with a value, open ones included, for a trend's change.
    public var first: Double?
    public var last: Double?
  }

  /// One series of a chart of several, computed over the panel's buckets by its own tracker.
  public struct Series: Sendable, Equatable {
    public var series: Panel.Series
    /// The unit its values are in, nil for a count of days or a metric; a duration is in seconds.
    public var unit: String?
    public var duration: Bool
    public var cells: [Cell]
    /// The whole span as one value, with its coverage.
    public var whole: SeriesBucket
    /// Its trend at each bucket, nil where it has no value.
    public var trend: [Double?]
    /// The compared period's value at each bucket.
    public var compare: [Double?]
    public var summary: Summary
  }

  /// Where today's goal period should be by now (`spec/engine/panels.md`, Pace): its target times
  /// the share of the period passed, by the clock for a day and by whole days, today counted, for
  /// a longer period. Under `at_most` it is a ceiling.
  public struct Pace: Sendable, Equatable {
    public var expected: Double
    /// The period's days elapsed, today counted, and all its days.
    public var elapsed: Int
    public var days: Int
    /// From 0 to 1: for a day, the time since the day's start over the day's length, 23, 24 or
    /// 25 hours; for a longer period, `elapsed` over `days`.
    public var share: Double
    /// The value so far less `expected`: above zero the value is past the pace line, ahead of it
    /// for `at_least` and over the ceiling for `at_most`; nil while the period has no value.
    public var difference: Double?
  }

  public var panel: Panel
  /// The first day of its weeks: the panel's `week_start`, else its tracker's, else
  /// `time.week_starts_on`.
  public var weekStart: Weekday
  /// The unit the values are in, nil for a count of days or a metric; a duration is in seconds.
  public var unit: String?
  public var duration: Bool
  /// Whether its days are marked done or not, as a check's are.
  public var marks: Bool
  public var span: DaySpan
  public var cells: [Cell]
  /// The whole span as one value, with its coverage.
  public var whole: SeriesBucket
  /// For a metric path, its value today (a day metric), now, or over the span (a period metric);
  /// nil for any other path.
  public var metric: FormulaValue?
  /// The goal's period that holds today, judged so far.
  public var goal: JudgedPeriod?
  /// The goal's line on the chart: its comparator in force, when the goal judges what the panel
  /// draws.
  public var line: GoalVersion.Comparator?
  /// The trend at each bucket, nil where it has no value.
  public var trend: [Double?]
  /// The compared period's value at each bucket, the open bucket like for like.
  public var compare: [Double?]
  public var groups: [Group]
  /// A query panel's rows.
  public var table: Table?
  /// A records panel's records.
  public var records: [Record]?
  public var streak: StreakResult?
  public var summary: Summary
  /// Each series of a chart of several, in the order written. `cells`, `trend`, `compare` and
  /// `groups` are then empty, and `whole` is the first series'.
  public var series: [Series] = []
  /// For `show: [pace]` on `progress` and `ring`, today's goal period's pace, when the goal's
  /// value adds up over its period.
  public var pace: Pace?
}

extension Formulas {
  /// A panel computed over this tracker's history, as of today. For a panel of several series,
  /// this tracker is the panel's, or its first series' when it names none, and its calendar and
  /// today give the days they share; `trackers` holds the formulas of every other tracker a series
  /// reads, by the name written.
  public func panel(_ panel: Panel, trackers: [String: Formulas] = [:]) -> PanelResult {
    let rules = history.rules
    let today = history.today
    let calendar = PeriodCalendar(
      weekStart: panel.weekStart ?? rules.weekStart ?? history.settings.weekStartsOn,
      yearStart: panel.yearStart ?? rules.yearStart ?? .januaryFirst)
    let span = span(of: panel, calendar: calendar)
    let selection = panel.selection
    let spans: [DaySpan] =
      panel.bucket.map { bucket in
        calendar.buckets(of: bucket, covering: span, origin: start, today: today).map(\.span)
      } ?? [span]
    let goal = panel.goal.flatMap { name in rules.goals.first { $0.name == name } }
    let version = goal?.version(on: today) ?? goal?.versions.last
    var judged: [Day: JudgedPeriod.State] = [:]
    if let goal, let bucket = panel.bucket, version?.period == .calendar(bucket),
      let first = spans.first?.first, let last = spans.last?.last
    {
      for period in history.periods(of: goal, from: first, through: Swift.min(last, today)) {
        judged[period.first] = period.state
      }
    }
    let cells =
      panel.drawn && panel.series.isEmpty
      ? spans.map { cell in
        PanelResult.Cell(
          bucket: bucket(selection, cell), goal: judged[cell.first],
          mark: cell.count == 1 ? mark(selection, cell.first) : nil)
      } : []
    let current = goal.flatMap { history.current($0) }
    let values = cells.map(\.bucket.value)
    let read = rules.judged(by: selection.path)
    let measured =
      selection.stat != .distinctDays && !rules.metrics.contains { $0.name == selection.path }
    var result = PanelResult(
      panel: panel, weekStart: calendar.weekStart,
      unit: measured && read.kind != .duration ? read.unit : nil,
      duration: measured && read.kind == .duration, marks: read.kind == .check, span: span,
      cells: cells,
      whole: bucket(selection, span),
      goal: current, line: nil, trend: [], compare: [], groups: [], table: nil, records: nil,
      streak: panel.streak ? streak() : nil,
      summary: summary(cells, values: values))
    if let path = selection.path, let declared = rules.metrics.first(where: { $0.name == path }) {
      result.metric =
        switch declared.level {
        case .day: metric(path, on: today)
        case .now: metric(path)
        case .period: metric(path, over: span)
        }
    }
    // A goal or a panel that names no path reads the primary, which may be a field or `dur`.
    let primary = rules.path ?? "value"
    let judging = panel.goalSeries.map { panel.series[$0].selection } ?? selection
    let samePath = (version?.field ?? primary) == (judging.path ?? primary)
    if samePath, version?.measure ?? .value == .value, judging.stat == nil || panel.bucket == nil {
      result.line = current?.comparator ?? version?.comparator
    }
    if panel.show.contains("pace"), [.progress, .ring].contains(panel.chart), let current {
      result.pace = pace(current)
    }
    if panel.drawn, !panel.series.isEmpty {
      result.series = panel.series.enumerated().map { index, item in
        (trackers[item.tracker] ?? self).series(
          item, spans: spans, span: span, compare: panel.compare,
          judged: index == panel.goalSeries ? judged : [:])
      }
      result.whole = result.series.first?.whole ?? result.whole
    } else if panel.drawn {
      result.trend = panel.trend.map { trend(of: $0, values: values, spans: spans) } ?? []
      if panel.compare != .none {
        result.compare = spans.map { compared(selection, $0, by: panel.compare, span: span) }
      }
      if let path = panel.groupBy { result.groups = groups(selection, by: path, spans: spans) }
      result.table = panel.query.map { table($0, filter: selection.filter, span: span) }
      if panel.records { result.records = records(span: span) }
    }
    return result
  }

  /// One series over the panel's buckets, read by this tracker.
  func series(
    _ item: Panel.Series, spans: [DaySpan], span: DaySpan, compare: Panel.Compare,
    judged: [Day: JudgedPeriod.State]
  ) -> PanelResult.Series {
    let selection = item.selection
    let cells = spans.map { cell in
      PanelResult.Cell(
        bucket: bucket(selection, cell), goal: judged[cell.first],
        mark: cell.count == 1 ? mark(selection, cell.first) : nil)
    }
    let values = cells.map(\.bucket.value)
    let read = rules.judged(by: selection.path)
    let measured =
      selection.stat != .distinctDays && !rules.metrics.contains { $0.name == selection.path }
    return PanelResult.Series(
      series: item, unit: measured && read.kind != .duration ? read.unit : nil,
      duration: measured && read.kind == .duration, cells: cells, whole: bucket(selection, span),
      trend: item.trend.map { trend(of: $0, values: values, spans: spans) } ?? [],
      compare: compare == .none
        ? [] : spans.map { compared(selection, $0, by: compare, span: span) },
      summary: summary(cells, values: values))
  }

  /// Where a goal's period holding today should be by now: its target times the share of the
  /// period passed, for a calendar period whose value adds up; nil for any other. A day's share
  /// is read off the clock, so a daily goal's pace moves through the day; a longer period's
  /// counts whole days, today among them, so its pace moves once a day.
  func pace(_ current: JudgedPeriod) -> PanelResult.Pace? {
    guard let version = current.version, case .calendar(let period)? = version.period,
      period != .lifetime, let comparator = current.comparator
    else { return nil }
    let target: Double
    switch comparator {
    case .atLeast(let value), .atMost(let value), .exactly(let value): target = value
    case .between: return nil
    }
    switch version.measure ?? .value {
    case .entries, .days, .distinct: break
    case .value:
      let read = rules.judged(by: version.field)
      let reducer = read.periodReducer ?? read.reducer
      guard !read.stock, [.sum, .count, .unionDuration].contains(reducer) else { return nil }
    case .slope, .minGap: return nil
    }
    let days = current.first.days(to: current.last) + 1
    let elapsed = Swift.min(days, Swift.max(1, current.first.days(to: history.today) + 1))
    var (passed, length) = (elapsed, days)
    if period == .day {
      // Real time over the window's real length, so a day of 23 or 25 hours still fills evenly
      // and reaches the whole target at the next day start.
      let window = boundary.window(of: history.today)
      length = Swift.max(1, window.milliseconds)
      passed = Swift.min(length, Swift.max(0, now.milliseconds - window.start.milliseconds))
    }
    let share = Double(passed) / Double(length)
    let expected = target * Double(passed) / Double(length)
    return PanelResult.Pace(
      expected: expected, elapsed: elapsed, days: days, share: share,
      difference: current.value.map { $0 - expected })
  }

  /// The days a panel draws, `window` spans of its period ending with the one holding today.
  func span(of panel: Panel, calendar: PeriodCalendar) -> DaySpan {
    let today = history.today
    switch panel.span {
    case .period(.lifetime):
      return DaySpan(first: Swift.min(start, today), last: today) ?? DaySpan(ordered: today, today)
    case .period(let period):
      guard var span = calendar.span(of: period, containing: today) else {
        return DaySpan(ordered: today, today)
      }
      for _ in 1..<panel.window {
        guard let earlier = calendar.span(of: period, containing: span.first.adding(days: -1))
        else { break }
        span = DaySpan(ordered: earlier.first, span.last)
      }
      return span
    case .rolling(let days):
      return DaySpan(ordered: today.adding(days: 1 - days * panel.window), today)
    case .dates(let first, let last):
      return DaySpan(ordered: first, last)
    case .cycle(let every, let anchor):
      let start = anchor.adding(
        days: Int((Double(anchor.days(to: today)) / Double(every)).rounded(.down)) * every)
      return DaySpan(
        ordered: start.adding(days: -every * (panel.window - 1)), start.adding(days: every - 1))
    }
  }

  /// A day's mark, by the precedence of `PLAN.md` §6.4: a satisfying entry, then `excused`,
  /// `skipped`, `na` and `failed`; an entry that satisfies nothing is `missed`.
  func mark(_ selection: Selection, _ day: Day) -> String? {
    let kept = (history.readings[day] ?? []).filter { keeps(selection, $0) }
    guard !kept.isEmpty else { return nil }
    if let done = kept.first(where: History.satisfies) {
      return done.status == "partial" ? "partial" : "done"
    }
    for status in ["excused", "skipped", "na", "failed"]
    where kept.contains(where: { $0.status == status }) {
      return status
    }
    return "missed"
  }

  func summary(_ cells: [PanelResult.Cell], values: [Double?]) -> PanelResult.Summary {
    let closed = cells.filter { $0.bucket.state == .closed && $0.bucket.last >= start }
    let numbers = closed.compactMap(\.bucket.value)
    return PanelResult.Summary(
      closed: closed.count, withData: numbers.count,
      mean: numbers.isEmpty ? nil : numbers.reduce(0, +) / Double(numbers.count),
      met: closed.count { $0.goal == .met },
      judged: closed.count { [.met, .partial, .missed].contains($0.goal) },
      highest: numbers.max(), first: values.compactMap { $0 }.first,
      last: values.compactMap { $0 }.last)
  }

  /// A trend at each bucket: a simple moving average of the last `n` buckets once half of them
  /// hold a value, an exponential one with `2 / (n + 1)` that waits over gaps, or a day metric's
  /// value on each bucket's last elapsed day. A bucket without a value of its own has no trend.
  func trend(of trend: Panel.Trend, values: [Double?], spans: [DaySpan]) -> [Double?] {
    switch trend {
    case .simple(let n):
      return values.indices.map { index in
        guard values[index] != nil else { return nil }
        let window = values[Swift.max(0, index - n + 1)...index].compactMap { $0 }
        return window.count * 2 >= n ? window.reduce(0, +) / Double(window.count) : nil
      }
    case .exponential(let n):
      let alpha = 2 / Double(n + 1)
      var level: Double?
      return values.map { value in
        guard let value else { return nil }
        level = level.map { $0 + alpha * (value - $0) } ?? value
        return level
      }
    case .metric(let name):
      guard rules.metrics.contains(where: { $0.name == name && $0.level == .day }) else {
        return []
      }
      return spans.map { span in
        guard span.first <= history.today else { return nil }
        return metric(name, on: Swift.min(span.last, history.today)).number
      }
    }
  }

  /// A bucket's value in the compared period, over as many days as the bucket has elapsed.
  func compared(_ selection: Selection, _ cell: DaySpan, by compare: Panel.Compare, span: DaySpan)
    -> Double?
  {
    guard cell.first <= history.today else { return nil }
    let elapsed = Swift.min(cell.last, history.today)
    func back(_ day: Day) -> Day {
      switch compare {
      case .samePeriodLastYear:
        Day.clamped(year: day.year - 1, month: day.month, day: day.dayOfMonth)
      default: day.adding(days: -span.count)
      }
    }
    return bucket(selection, DaySpan(ordered: back(cell.first), back(elapsed))).value
  }

  /// The groups of a panel split by a field, the largest total first, each with its value in
  /// every bucket.
  func groups(_ selection: Selection, by path: String, spans: [DaySpan]) -> [PanelResult.Group] {
    guard let first = spans.first?.first, let last = spans.last?.last else { return [] }
    var names: [String] = []
    for offset in 0...first.days(to: last) {
      for reading in history.readings[first.adding(days: offset)] ?? []
      where keeps(selection, reading) {
        let name = reading.value(of: path, history.rules) ?? Self.noGroup
        if !names.contains(name) { names.append(name) }
      }
    }
    let groups = names.map { name in
      var grouped = selection
      grouped.group = (path, name)
      let values = spans.map { bucket(grouped, $0).value }
      return PanelResult.Group(
        name: name, values: values, total: values.compactMap { $0 }.reduce(0, +))
    }
    // Equal totals keep the order their groups first appear in.
    return groups.enumerated().sorted {
      ($1.element.total, $0.offset) < ($0.element.total, $1.offset)
    }
    .map(\.element)
  }
}
