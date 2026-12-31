import UnicordFormat

/// What a series reads of a tracker's entries (`spec/engine/panels.md`, Values): a path, how a
/// bucket's values combine, and the entries it keeps.
public struct Selection: Sendable, Equatable {
  /// How a day's and a bucket's values combine.
  public enum Stat: Sendable, Equatable {
    /// A reducer, applied within a day and rolled up across days as the reducer rolls up.
    case reducer(Reducer)
    /// The days with an eligible entry.
    case distinctDays
    /// A stat this reader does not compute: its values are uncertain.
    case unsupported
  }

  /// The path read: nil for the primary, or a field, `dur` or a day metric.
  public var path: String?
  /// Nil for the path's own reducer.
  public var stat: Stat?
  /// Nil keeps every entry.
  public var filter: Predicate?
  /// A series' own `where`, which holds together with the panel's `filter`.
  public var seriesFilter: Predicate?
  /// A field and one of its values that an entry must hold, for one group of a grouped series;
  /// an entry without the field is in the group `(none)`.
  public var group: (path: String, value: String)?

  public init(path: String? = nil, stat: Stat? = nil, filter: Predicate? = nil) {
    self.path = path
    self.stat = stat
    self.filter = filter
  }

  /// A stat as a panel writes it (`spec/format/dashboard.md`, Panels): a reducer or
  /// `distinct_days`; any other is unsupported.
  public static func stat(_ word: String) -> Stat {
    if word == "distinct_days" { return .distinctDays }
    return Reducer(rawValue: word).map(Stat.reducer) ?? .unsupported
  }

  public static func == (lhs: Selection, rhs: Selection) -> Bool {
    lhs.path == rhs.path && lhs.stat == rhs.stat && lhs.filter == rhs.filter
      && lhs.seriesFilter == rhs.seriesFilter && lhs.group?.path == rhs.group?.path
      && lhs.group?.value == rhs.group?.value
  }
}

/// One bucket of a series: its days, its state against today, its value and its coverage.
public struct SeriesBucket: Sendable, Equatable {
  public var first: Day
  public var last: Day
  public var state: BucketState
  /// Nil when nothing was entered, or when the value is uncertain; never a stand-in zero.
  public var value: Double?
  /// Something this reader does not compute stands behind the value, which is left out.
  public var uncertain: Bool
  /// The days of the bucket with an entry the selection keeps.
  public var daysWithData: Int
  /// The days the bucket counts: from the tracker's start, today only once it has data.
  public var days: Int
}

extension Formulas {
  /// The buckets of `period` that hold a day of `first...last`, each with its value and coverage
  /// (`spec/engine/fixtures.md`, `series`). A bucket the range cuts keeps its whole span.
  public func buckets(
    _ selection: Selection, of period: Period, from first: Day, through last: Day,
    calendar: PeriodCalendar? = nil
  ) -> [SeriesBucket] {
    guard let range = DaySpan(first: first, last: last) else { return [] }
    let calendar = calendar ?? history.calendar(nil)
    return calendar.buckets(of: period, covering: range, origin: start, today: history.today)
      .map { bucket(selection, $0.span) }
  }

  /// The value and coverage of the days `span` holds. A future-dated entry counts in the bucket of
  /// its date; the coverage counts only the days that have begun.
  public func bucket(_ selection: Selection, _ span: DaySpan) -> SeriesBucket {
    let today = history.today
    let state = Bucket(span: span, today: today)
    let metricPath = selection.path.map { path in rules.metrics.contains { $0.name == path } }
    let last = metricPath == true ? Swift.min(span.last, today) : span.last
    let days =
      span.first > last
      ? []
      : (0...span.first.days(to: last)).map {
        span.first.adding(days: $0)
      }
    // Before the tracker measures there is nothing to read, not even a limit's zero.
    let values = days.map {
      $0 < start ? (value: Reduced(number: nil), entries: 0, values: 0) : day(selection, $0)
    }
    let begun = zip(days, values).filter { $0.0 <= today }
    let withData = begun.count { $0.0 >= start && $0.1.entries > 0 }
    let todayHasData = begun.last.map { $0.0 == today && $0.1.entries > 0 } ?? false
    var result = SeriesBucket(
      first: span.first, last: span.last, state: state.state, value: nil, uncertain: false,
      daysWithData: withData,
      days: state.countedDays(origin: start, todayHasData: todayHasData))
    if let path = selection.path,
      rules.metrics.contains(where: { $0.name == path && $0.level == .period })
    {
      // A period metric is evaluated once over the bucket, never rolled up from its days.
      switch metric(path, over: span) {
      case .number(let value, _): result.value = value
      case .uncertain: result.uncertain = true
      default: break
      }
      return result
    }
    if values.contains(where: \.value.uncertain) {
      result.uncertain = true
      return result
    }
    result.value = rollup(selection, values.map(\.value), values: values.map(\.values))
    return result
  }

  /// The first day the tracker measures, from which buckets count their days: its `created` or
  /// its first entry's day, whichever is earlier, else today.
  var start: Day { origin ?? history.today }

  /// One logical day's value of a selection, with the entries it keeps and how many of them hold
  /// a value.
  func day(_ selection: Selection, _ day: Day) -> (value: Reduced, entries: Int, values: Int) {
    let rules = history.rules
    let closed = day < history.today
    if let path = selection.path, rules.metrics.contains(where: { $0.name == path }) {
      let kept = (history.readings[day] ?? []).count(where: { keeps(selection, $0) })
      if rules.metrics.contains(where: { $0.name == path && $0.level == .period }) {
        return (Reduced(number: nil), kept, 0)
      }
      // A time, date or text has no number to chart; the metric's own value shows it.
      switch metric(path, on: day) {
      case .number(let value, _): return (Reduced(number: value), kept, 1)
      case .uncertain: return (Reduced(number: nil, uncertain: true), kept, 0)
      default: return (Reduced(number: nil), kept, 0)
      }
    }
    var read = rules.judged(by: selection.path)
    if case .reducer(let reducer)? = selection.stat {
      if read.kind != .other { read.reducer = reducer }
    }
    let reread = read == rules ? nil : read
    let kept = (history.readings[day] ?? []).filter { keeps(selection, $0) }.map {
      reread.map($0.reading(by:)) ?? $0
    }
    let values = kept.count { $0.number != nil }
    if selection.stat == .distinctDays {
      let done = kept.contains { !$0.failed }
      return (Reduced(number: kept.isEmpty ? nil : done ? 1 : 0), kept.count, values)
    }
    if selection.stat == .unsupported {
      return (Reduced(number: nil, uncertain: true), kept.count, values)
    }
    return (TodayNumbers.reduce(kept, rules: read, closed: closed), kept.count, values)
  }

  /// Whether an entry is one the selection keeps: it meets the filters and holds the group's value.
  func keeps(_ selection: Selection, _ reading: Reading) -> Bool {
    for filter in [selection.filter, selection.seriesFilter].compactMap(\.self)
    where !filter.holds(reading, history.rules) {
      return false
    }
    if let group = selection.group {
      return (reading.value(of: group.path, history.rules) ?? Self.noGroup) == group.value
    }
    return true
  }

  /// The group of an entry without the grouping field.
  public static let noGroup = "(none)"

  /// A bucket's day values rolled up as their reducer rolls up across days (`PLAN.md` §6.4): sums
  /// and counts add, a mean is day-weighted, `last` and a stock take the latest, `any` counts the
  /// days done, and `distinct_days` counts the days with an entry; a pipeline combines them by its
  /// period level, each day weighing its `values` under `weight: entry`. Nil when no day has a
  /// value.
  func rollup(_ selection: Selection, _ values: [Reduced], values counts: [Int]) -> Double? {
    let numbers = values.compactMap(\.number)
    guard !numbers.isEmpty else { return nil }
    if let path = selection.path, history.rules.metrics.contains(where: { $0.name == path }) {
      return numbers.last
    }
    let judged = history.rules.judged(by: selection.path)
    var reducer = judged.reducer
    switch selection.stat {
    case .distinctDays?: return Double(numbers.count { $0 > 0 })
    case .reducer(let written)?: reducer = written
    case .unsupported?: return nil
    case nil: break
    }
    if judged.stock, selection.stat == nil {
      return numbers.last
    }
    if judged.periodReducer != nil, selection.stat == nil {
      return judged.combine(zip(values, counts).map { ($0.number, $1) })
    }
    switch reducer {
    case .sum?, .count?, .unionDuration?: return numbers.reduce(0, +)
    case .mean?: return numbers.reduce(0, +) / Double(numbers.count)
    case .min?: return numbers.min()
    case .max?: return numbers.max()
    case .first?: return numbers.first
    case .last?: return numbers.last
    case .any?: return Double(numbers.count { $0 > 0 })
    case nil: return nil
    }
  }
}
