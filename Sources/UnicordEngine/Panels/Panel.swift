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

  /// Which of a chart's two scales a series takes. They are drawn as two plots stacked in the
  /// panel and sharing its days, `left` above `right`, each with its own scale.
  public enum Axis: String, Sendable {
    case left, right
  }

  /// One of the values a chart of several draws (`spec/format/dashboard.md`, Series): the
  /// tracker it reads, what it reads of it, and how and on which scale it is drawn.
  public struct Series: Sendable, Equatable {
    /// The tracker it reads, by the name the panel writes.
    public var tracker: String
    public var selection: Selection
    /// `line` or `bars`.
    public var chart: Chart
    public var axis: Axis
    public var trend: Trend?
    /// Its name in the legend, when the panel writes one.
    public var label: String?
  }

  /// The tracker named, nil when the panel names its sources another way.
  public var tracker: String?
  /// The values drawn on one chart, from `series` or one per tracker of `trackers`; empty for a
  /// panel of one value.
  public var series: [Series]
  /// The series the panel's goal judges, by its place in `series`; the goal's line is drawn on
  /// that series' scale.
  public var goalSeries: Int?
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
  /// `panel_invalid`, `panel_axis_mismatch` and `link_unresolved`, for a tracker a series reads
  /// that is not given, leave it out.
  public var problems: [String]
  /// The panel asks for what this reader does not compute: a query, several sources, a formula, a
  /// nested path or a stat it does not know. Nothing is drawn for it, and nothing is guessed.
  public var unsupported: Bool

  /// The panel `written`, of a dashboard whose period is `period`. `rules` are its tracker's, or,
  /// for a panel that names none, its first series' tracker's, whose `view` it takes. `trackers`
  /// holds the rules of every tracker the panel or its series name, by the name written; without
  /// it, every name reads `rules`.
  public init(
    _ written: Value, dashboardPeriod period: Value?, rules: TrackerRules,
    trackers: [String: TrackerRules]? = nil
  ) {
    let view = rules.definition["view"]
    tracker = written["tracker"]?.string
    problems = []
    series = []
    let statWord = written["stat"]?.string
    records = statWord == "records"
    let sources = ["tracker", "trackers", "tag", "formula"].count { written[$0] != nil }
    let queried = ["source", "columns", "having", "sort", "limit"].contains { written[$0] != nil }
    query = written["source"] == nil ? nil : Query(written, rules: rules)
    let several = written["series"]?.items
    let listed = written["trackers"]?.items?.compactMap(\.string)
    unsupported =
      (queried && query == nil)
      || (several == nil && listed == nil && (sources != 1 || tracker == nil))
    // A query or records are drawn as a table unless the chart says otherwise; series as a line.
    let chartWord =
      written["chart"]?.string
      ?? (queried || records
        ? Chart.table.rawValue : several != nil ? Chart.line.rawValue : view?["chart"]?.string)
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
    if let several {
      resolve(several.map(Written.init), written, rules: rules, trackers: trackers)
    } else if let listed {
      // `trackers` draws one series each on a line or bars, and nothing on another chart.
      if sources != 1 || ![.line, .bars].contains(chart) {
        unsupported = true
      } else {
        resolve(
          listed.map { Written(tracker: $0) }, written, rules: rules, trackers: trackers,
          listed: true)
      }
    }
    // Each code once, in the order first raised.
    problems = problems.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
  }

  /// The series a panel writes, or one per tracker of `trackers`, each with what it reads and its
  /// scale, and the checks `spec/format/dashboard.md` (Series, Checks) makes of them.
  private mutating func resolve(
    _ items: [Written], _ written: Value, rules: TrackerRules, trackers: [String: TrackerRules]?,
    listed: Bool = false
  ) {
    let named = written["tracker"]?.string
    // Series read a partitioned tracker's partitions together, and split by nothing else.
    let grouped = written["group_by"].map { $0.string != "none" } ?? false
    groupBy = nil
    if !listed {
      // A panel of series names its tracker, or none when every series names its own, and no
      // other source.
      let others = ["trackers", "tag", "formula"].contains { written[$0] != nil }
      let unnamed = named == nil && items.contains { $0.tracker == nil }
      if others || unnamed || grouped || ![.line, .bars].contains(chart) {
        problems.append("panel_invalid")
      }
    } else if grouped {
      unsupported = true
    }
    let first = named ?? items.first?.tracker ?? ""
    func lookup(_ name: String) -> TrackerRules? {
      guard let trackers else { return rules }
      return trackers[name] ?? (name == first ? rules : nil)
    }
    let panelTrend = trend
    var resolved: [(series: Series, dimension: String, axis: Axis?)] = []
    for item in items {
      let name = item.tracker ?? named ?? first
      guard let own = lookup(name) else {
        problems.append("link_unresolved")
        continue
      }
      var selection = self.selection
      selection.path = item.path ?? selection.path
      if let word = item.stat { selection.stat = Selection.stat(word) }
      if let filter = item.filter {
        selection.seriesFilter = filter.string.flatMap(Predicate.init)
        if selection.seriesFilter?.computable(own) != true { unsupported = true }
      }
      // The panel's `where` reads each series' own tracker's entries too.
      if let filter = selection.filter, !filter.computable(own) { unsupported = true }
      if selection.stat == .unsupported { unsupported = true }
      if let path = selection.path, !Self.holds(path, own) {
        if path.contains(".") { unsupported = true } else { problems.append("panel_invalid") }
      }
      let series = Series(
        tracker: name, selection: selection,
        chart: item.chart.flatMap(Chart.init(rawValue:)) ?? chart, axis: item.axis ?? .left,
        trend: item.trend.map(Self.trend) ?? panelTrend, label: item.label)
      resolved.append((series, Self.dimension(selection, own), item.axis))
    }
    if streak || records { unsupported = true }
    // Each series takes the scale it names, else the scale holding its dimension, else `left`
    // while it holds none, else `right`, in the order written.
    var scales: [Axis: Set<String>] = [.left: [], .right: []]
    for index in resolved.indices {
      let dimension = resolved[index].dimension
      let axis: Axis =
        resolved[index].axis
        ?? [Axis.left, .right].first { scales[$0]?.contains(dimension) == true }
        ?? (scales[.left]?.isEmpty == true ? .left : .right)
      resolved[index].series.axis = axis
      scales[axis, default: []].insert(dimension)
    }
    if scales.values.contains(where: { $0.count > 1 }) { problems.append("panel_axis_mismatch") }
    series = resolved.map(\.series)
    // A goal judges a series of the panel's own tracker, of the path the goal judges.
    if !listed, let goal {
      let version = rules.goals.first { $0.name == goal }?.versions.last
      let primary = rules.path ?? "value"
      goalSeries = series.firstIndex { item in
        item.tracker == named
          && (item.selection.path ?? primary) == (version?.field ?? primary)
      }
      if goalSeries == nil { problems.append("panel_invalid") }
    }
  }

  /// The dimension a selection's values are in, as a key: a unit's base dimensions, a unit the
  /// registry does not know by its name, and the empty key for values without a unit, such as
  /// counts and `scale` fields, which count as one dimension (`spec/format/units.md`).
  static func dimension(_ selection: Selection, _ rules: TrackerRules) -> String {
    if selection.stat == .distinctDays || selection.stat == .reducer(.count) { return "" }
    if let path = selection.path, rules.metrics.contains(where: { $0.name == path }) { return "" }
    let read = rules.judged(by: selection.path)
    guard let unit = read.kind == .duration ? "s" : read.unit else { return "" }
    guard let resolved = rules.units.registry.resolve(unit) else { return "unit " + unit }
    return resolved.dimension.sorted { $0.key < $1.key }.map { "\($0.key)^\($0.value)" }
      .joined(separator: " ")
  }

  /// One series as written: a path of the panel's tracker, a mapping, or a tracker of
  /// `trackers`.
  private struct Written {
    var tracker: String?
    var path: String?
    var stat: String?
    var filter: Value?
    var chart: String?
    var axis: Axis?
    var trend: String?
    var label: String?

    init(tracker: String) { self.tracker = tracker }

    init(_ value: Value) {
      tracker = value["tracker"]?.string
      path = value.string ?? value["field"]?.string
      stat = value["stat"]?.string
      filter = value["where"]
      chart = value["chart"]?.string
      axis = value["axis"]?.string.flatMap(Axis.init(rawValue:))
      trend = value["trend"]?.string
      label = value["label"]?.string
    }
  }

  /// Whether the panel is drawn: its keys agree and this reader computes it.
  public var drawn: Bool { !unsupported && problems.allSatisfy { $0 == "chart_unsupported" } }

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

  /// Whether a tracker holds a path: the primary, a field, the universal `dur`, or a metric. Every
  /// entry may carry a `dur`, a point entry's written as a field (`spec/format/fields.md`).
  static func holds(_ path: String, _ rules: TrackerRules) -> Bool {
    path == "value" || path == rules.path || path == "dur"
      || rules.definition.at(["fields", path]) != nil
      || rules.metrics.contains { $0.name == path }
  }
}
