import UnicordFormat

/// One panel of a dashboard as the engine resolves it for one tracker (`spec/format/dashboard.md`,
/// Panels and Resolution; `spec/engine/panels.md`): each key the panel writes, else the tracker's
/// `view`, else the default for its primary.
public struct Panel: Sendable, Equatable {
  /// The charts this version draws.
  public enum Chart: String, Sendable, CaseIterable {
    case number, progress, ring, bars, line, heatmap, strip, table
  }

  /// The days a panel draws: the period holding today, the last days, two dates, or a cycle.
  public enum Span: Sendable, Equatable {
    case period(Period)
    case rolling(Int)
    case dates(Day, Day)
    case cycle(every: Int, anchor: Day)
  }

  public enum Compare: String, Sendable {
    case none
    case previousPeriod = "previous_period"
    case samePeriodLastYear = "same_period_last_year"
  }

  /// A trend line: a moving average over the last buckets, an exponential one, or a day metric.
  public enum Trend: Sendable, Equatable {
    case simple(Int)
    case exponential(Int)
    case metric(String)
  }

  /// The tracker named, nil when the panel names its sources another way.
  public var tracker: String?
  public var chart: Chart
  public var span: Span
  /// Each bar, point or cell; nil draws the whole span as one value.
  public var bucket: Period?
  public var window: Int
  public var selection: Selection
  /// `streak` as the stat: the panel shows the tracker's streak.
  public var streak: Bool
  /// `records` as the stat: the panel lists the tracker's records as a table.
  public var records: Bool
  public var goal: String?
  public var compare: Compare
  public var trend: Trend?
  /// The field the panel splits by, nil for none.
  public var groupBy: String?
  /// A query panel's keys; nil for a panel of buckets.
  public var query: Query?
  public var size: String?
  public var surfaces: [String]
  public var show: [String]
  public var label: String?
  public var weekStart: Weekday?
  public var yearStart: MonthDay?
  /// The diagnostic codes the panel raises: `chart_unsupported` draws it as a number;
  /// `panel_invalid` leaves it out.
  public var problems: [String]
  /// The panel asks for what this reader does not compute: a query, several sources, a formula, a
  /// nested path or a stat it does not know. Nothing is drawn for it, and nothing is guessed.
  public var unsupported: Bool

  /// The panel `written`, of a dashboard whose period is `period`, for the tracker `rules` reads.
  public init(_ written: Value, dashboardPeriod period: Value?, rules: TrackerRules) {
    let view = rules.definition["view"]
    tracker = written["tracker"]?.string
    problems = []
    let statWord = written["stat"]?.string
    records = statWord == "records"
    let sources = ["tracker", "trackers", "tag", "formula"].count { written[$0] != nil }
    let queried = ["source", "columns", "having", "sort", "limit"].contains { written[$0] != nil }
    query = written["source"] == nil ? nil : Query(written, rules: rules)
    unsupported = (queried && query == nil) || sources != 1 || tracker == nil
    // A query or records are drawn as a table unless the chart says otherwise.
    let chartWord =
      written["chart"]?.string
      ?? (queried || records ? Chart.table.rawValue : view?["chart"]?.string)
    if let chartWord, Chart(rawValue: chartWord) == nil {
      problems.append("chart_unsupported")
    }
    chart =
      chartWord.flatMap(Chart.init(rawValue:)) ?? (chartWord == nil ? Self.chart(rules) : .number)
    let spanValue = written["period"] ?? period ?? view?["period"]
    span = spanValue.flatMap(Self.span) ?? .period(chart == .bars || chart == .line ? .month : .day)
    window = Swift.max(1, written["window"]?.integer ?? 1)
    let bucketWord = written["bucket"]?.string
    let drawsOne = [.number, .progress, .ring].contains(chart)
    bucket =
      query != nil || records
      ? nil : bucketWord.flatMap(Period.init(rawValue:)) ?? (drawsOne ? nil : Self.bucket(span))
    if chart == .table, query == nil, !records { unsupported = true }
    if records, chart != .table || query != nil { unsupported = true }
    var selection = Selection(path: written["field"]?.string)
    if let filter = written["where"] {
      selection.filter = filter.string.flatMap(Predicate.init)
      if selection.filter?.computable(rules) != true { unsupported = true }
    }
    streak = statWord == "streak"
    if let statWord, !streak, !records {
      selection.stat = Selection.stat(statWord)
      if selection.stat == .unsupported { unsupported = true }
    }
    self.selection = selection
    goal = written["goal"]?.string
    compare = written["compare"]?.string.flatMap(Compare.init(rawValue:)) ?? .none
    // The tracker's view charts its primary, so its trend falls back only to a panel of that.
    let viewTrend = selection.path == nil ? view?["trend"] : nil
    trend = (written["trend"] ?? viewTrend)?.string.flatMap(Self.trend)
    switch written["group_by"] {
    case _ where query != nil: groupBy = nil
    case nil: groupBy = rules.partition
    case let value? where value.string == "none": groupBy = nil
    case let value?:
      groupBy = value.string
      if groupBy == nil { unsupported = true }
    }
    size = written["size"]?.string
    surfaces = written["on"]?.items?.compactMap(\.string) ?? ["menu", "window", "widget"]
    show = written["show"]?.items?.compactMap(\.string) ?? []
    label = written["label"]?.string
    weekStart = written["week_start"]?.string.flatMap { Weekday(word: $0) }
    yearStart = written["year_start"]?.string.flatMap { MonthDay($0) }
    if let path = selection.path, !Self.holds(path, rules) {
      if path.contains(".") { unsupported = true } else { problems.append("panel_invalid") }
    }
    if let path = groupBy, !Self.holds(path, rules) { unsupported = true }
    if let goal, !rules.goals.contains(where: { $0.name == goal }) {
      problems.append("panel_invalid")
    }
    if let bucket, case .period(let whole) = span, Self.length(bucket) > Self.length(whole) {
      problems.append("panel_invalid")
    }
  }

  /// Whether the panel is drawn: its keys agree and this reader computes it.
  public var drawn: Bool { !unsupported && !problems.contains("panel_invalid") }

  /// The chart a tracker's primary takes when neither the panel nor its `view` names one: a strip
  /// for a check, bars for an amount that adds up, a line for a level.
  static func chart(_ rules: TrackerRules) -> Chart {
    switch rules.kind {
    case .check: .strip
    case .scale: .line
    case .other: .number
    default: rules.stock || (rules.periodReducer ?? rules.reducer) == .mean ? .line : .bars
    }
  }

  /// The bucket a span takes when the panel names none: days up to a quarter, weeks up to a year,
  /// months past it.
  static func bucket(_ span: Span) -> Period {
    switch span {
    case .period(let period): period == .lifetime ? .month : period == .year ? .week : .day
    case .rolling(let days): days <= 92 ? .day : days <= 366 ? .week : .month
    case .dates(let first, let last): first.days(to: last) < 92 ? .day : .week
    case .cycle: .day
    }
  }

  static func length(_ period: Period) -> Int {
    Period.allCases.firstIndex(of: period) ?? 0
  }

  static func span(_ value: Value) -> Span? {
    if let word = value.string { return Period(rawValue: word).map(Span.period) }
    if let rolling = value["rolling"]?.string, rolling.hasSuffix("d"),
      let days = Int(rolling.dropLast()), days > 0
    {
      return .rolling(days)
    }
    if let first = value["from"]?.string.flatMap({ Day($0) }),
      let last = value["to"]?.string.flatMap({ Day($0) }), first <= last
    {
      return .dates(first, last)
    }
    if let every = value["every_days"]?.integer, every > 0,
      let anchor = value["anchor"]?.string.flatMap({ Day($0) })
    {
      return .cycle(every: every, anchor: anchor)
    }
    return nil
  }

  static func trend(_ word: String) -> Trend? {
    if word == "none" { return nil }
    for (prefix, make) in [("sma:", Trend.simple), ("ema:", Trend.exponential)]
    where word.hasPrefix(prefix) {
      return Int(word.dropFirst(prefix.count)).flatMap { $0 > 0 ? make($0) : nil }
    }
    return .metric(word)
  }

  /// Whether a tracker holds a path: the primary, a field, the duration of a session, or a metric.
  static func holds(_ path: String, _ rules: TrackerRules) -> Bool {
    path == "value" || path == rules.path || (path == "dur" && rules.session)
      || rules.definition.at(["fields", path]) != nil
      || rules.metrics.contains { $0.name == path }
  }
}
