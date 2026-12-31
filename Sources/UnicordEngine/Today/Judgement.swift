/// The settings judgement reads (`spec/engine/defaults.md`, The five default rules), each with
/// its catalogue default. A tracker's own key beats each.
public struct JudgementSettings: Hashable, Sendable {
  /// `judgement.first_partial_period`.
  public enum FirstPartialPeriod: String, Sendable {
    case notJudged = "not_judged"
    case judged
  }

  /// `judgement.prorate_excused`.
  public enum ProrateExcused: String, Sendable {
    case atLeast = "at_least"
    case none
  }

  /// `judgement.backfills_in_streaks`.
  public enum Backfills: String, Sendable {
    case countMarked = "count_marked"
    case ignore
  }

  public var firstPartialPeriod: FirstPartialPeriod
  public var prorateExcused: ProrateExcused
  public var backfillsInStreaks: Backfills
  /// `time.week_starts_on`, for a tracker and a goal that write no `week_start`.
  public var weekStartsOn: Weekday

  public init(
    firstPartialPeriod: FirstPartialPeriod = .notJudged, prorateExcused: ProrateExcused = .atLeast,
    backfillsInStreaks: Backfills = .countMarked, weekStartsOn: Weekday = .monday
  ) {
    self.firstPartialPeriod = firstPartialPeriod
    self.prorateExcused = prorateExcused
    self.backfillsInStreaks = backfillsInStreaks
    self.weekStartsOn = weekStartsOn
  }

  /// Every setting at its default.
  public static let defaults = JudgementSettings()
}

/// One tracker's history as judgement reads it: its rules, its readings by logical day, today and
/// the settings. Pure: today comes from the caller's clock and zone.
public struct History: Sendable {
  public var rules: TrackerRules
  public var readings: [Day: [Reading]]
  public var today: Day
  public var settings: JudgementSettings
  /// The day boundary and the instant a goal whose `field` names a metric evaluates it with;
  /// without them such a goal is uncertain. `Formulas` gives its own.
  public var boundary: DayBoundary?
  public var now: Instant?

  public init(
    rules: TrackerRules, readings: [Day: [Reading]], today: Day,
    settings: JudgementSettings = .defaults, boundary: DayBoundary? = nil, now: Instant? = nil
  ) {
    self.rules = rules
    self.readings = readings
    self.today = today
    self.settings = settings
    self.boundary = boundary
    self.now = now
  }

  /// The calendar a goal's periods follow: its own week and year start, else the tracker's, else
  /// the settings'.
  func calendar(_ version: GoalVersion?) -> PeriodCalendar {
    PeriodCalendar(
      weekStart: version?.weekStart ?? rules.weekStart ?? settings.weekStartsOn,
      yearStart: version?.yearStart ?? rules.yearStart ?? .januaryFirst)
  }
}

/// One period of a goal as judged (`PLAN.md` §6.5): its days, its state, its value, the target in
/// force and the credit, and what is left to the target.
public struct JudgedPeriod: Sendable, Equatable {
  public enum State: String, Sendable, Equatable {
    case met, partial, missed, open, uncertain, notJudged, beforeStart, future
  }

  public var first: Day
  public var last: Day
  public var state: State
  /// The judged value, nil when it is missing.
  public var value: Double?
  /// The comparator in force, its targets in the judged value's unit and prorated for excused
  /// days; nil when the version writes none this reader reads.
  public var comparator: GoalVersion.Comparator?
  /// From 0 to 1, nil while the period has no target or an uncertain value.
  public var credit: Double?
  /// What is left before the target: for `at_least`, how far the value is below it, never
  /// negative; for `at_most` and `exactly`, the target less the value, negative once past it. A
  /// missing value leaves the whole target. Nil for `between` and without a target.
  public var remaining: Double?
  /// The unit of the judged value; nil for a count of entries, days or values.
  public var unit: String?
  /// The judged value is a duration, in seconds.
  public var duration: Bool
  /// The judged value counts the days a check was done.
  public var daysDone: Bool
  /// The version judged, nil before the goal's first one.
  public var version: GoalVersion?
}

extension History {
  /// The periods of a goal whose days meet `first...last`, in time order.
  public func periods(of goal: Goal, from first: Day, through last: Day) -> [JudgedPeriod] {
    spans(of: goal, from: first, through: last).map { judge(goal, $0) }
  }

  /// The period of a goal that holds `today`, judged so far; nil when no version is in force.
  public func current(_ goal: Goal) -> JudgedPeriod? {
    guard goal.version(on: today) != nil else { return nil }
    return spans(of: goal, from: today, through: today).first.map { judge(goal, $0) }
  }

  /// For a goal judged day by day, the days of the week holding today it met, and the days of
  /// that week judged so far: closed days, and today once met (`spec/engine/goals.md`, Days met in
  /// a week). Nil for a goal of another period.
  public func daysMet(_ goal: Goal) -> (met: Int, judged: Int)? {
    let version = goal.version(on: today)
    guard version?.period == .calendar(.day),
      let week = calendar(version).span(of: .week, containing: today)
    else { return nil }
    let days = periods(of: goal, from: week.first, through: today)
    let judged = days.filter { [.met, .partial, .missed].contains($0.state) }
    return (judged.count { $0.state == .met }, judged.count)
  }

  /// The spans of a goal's periods that meet `first...last`, as the version in force at `last`
  /// cuts them, else its first version.
  func spans(of goal: Goal, from first: Day, through last: Day) -> [DaySpan] {
    guard let version = goal.version(on: last) ?? goal.versions.first, first <= last else {
      return []
    }
    switch version.period {
    case nil: return []
    case .calendar(.lifetime):
      let start = ([version.from] + readings.keys).min() ?? version.from
      return DaySpan(first: start, last: Swift.max(start, today)).map { [$0] } ?? []
    case .calendar(let period):
      let calendar = calendar(version)
      var spans: [DaySpan] = []
      var day = first
      while day <= last, let span = calendar.span(of: period, containing: day) {
        spans.append(span)
        day = span.last.adding(days: 1)
      }
      return spans
    case .everyDays(let length, let anchor):
      var spans: [DaySpan] = []
      let offset = anchor.days(to: first)
      var start = anchor.adding(
        days: Int((Double(offset) / Double(length)).rounded(.down)) * length)
      while start <= last {
        spans.append(DaySpan(ordered: start, start.adding(days: length - 1)))
        start = start.adding(days: length)
      }
      return spans
    }
  }

  /// One period of a goal judged by the version in force on its first day; the goal's first
  /// version, when it starts inside the period, judges it as its first partial period.
  func judge(_ goal: Goal, _ span: DaySpan) -> JudgedPeriod {
    var period = JudgedPeriod(
      first: span.first, last: span.last, state: .beforeStart, value: nil, comparator: nil,
      credit: nil, remaining: nil, unit: nil, duration: false, daysDone: false, version: nil)
    var firstPartial = false
    let version: GoalVersion
    if let inForce = goal.version(on: span.first) {
      version = inForce
    } else if let earliest = goal.versions.first, span.contains(earliest.from) {
      version = earliest
      firstPartial = true
    } else {
      return period
    }
    period.version = version
    let judgedRules = rules.judged(by: version.field)
    let counts = version.measure != .value && version.measure != nil
    period.unit = counts ? nil : judgedRules.unit
    period.duration = !counts && judgedRules.kind == .duration
    period.daysDone =
      !counts && judgedRules.reducer == .any && version.period != .day
      && (judgedRules.periodReducer ?? .sum) == .sum
    guard span.first <= today else {
      period.state = .future
      return period
    }
    let closed = span.last < today
    let days = (0...span.first.days(to: Swift.min(span.last, today))).map {
      span.first.adding(days: $0)
    }
    let metric = metricMeasure(version, span)
    let (reduced, judged) =
      metric ?? TodayNumbers.measure(version, history: self, days: days, closed: closed)
    if metric != nil { period.unit = judged.unit }
    period.value = reduced.number
    guard var comparator = version.comparator, !reduced.uncertain else {
      period.state = .uncertain
      return period
    }
    // A quoted target converts to the judged value's unit, the file's own units included.
    if !counts, let unit = version.targetUnit, unit != judged.unit {
      guard let target = judged.unit,
        let converted = comparator.converted(by: {
          judged.units.convert($0, from: unit, to: target)
        })
      else {
        period.state = .uncertain
        return period
      }
      comparator = converted
    }
    let whole = counts || judged.kind == .count || judged.kind == .occurrence
    if version.tapers, case .atMost(let target) = comparator {
      guard let limit = tapered(target, version, span, judged: judged, whole: whole) else {
        period.state = .uncertain
        return period
      }
      comparator = limit
    }
    if settings.prorateExcused == .atLeast, case .atLeast(let target) = comparator, span.count > 1 {
      let excused = days.count { day in
        let all = readings[day] ?? []
        return all.contains { $0.status == "excused" } && !all.contains(where: Self.satisfies)
      }
      if excused > 0 {
        let share = target * Double(span.count - excused) / Double(span.count)
        comparator = .atLeast(whole ? share.rounded(.up) : share)
      }
    }
    period.comparator = comparator
    period.state =
      JudgedPeriod.State(
        rawValue: TodayNumbers.judge(reduced.number, comparator, closed: closed).rawValue)
      ?? .uncertain
    if firstPartial, closed, settings.firstPartialPeriod == .notJudged { period.state = .notJudged }
    period.credit = comparator.credit(reduced.number)
    period.remaining = comparator.remaining(reduced.number)
    // A closed period short of its target counts in part when the version says so.
    if version.partialCredit, closed, period.state == .missed, let credit = period.credit,
      credit > 0, credit < 1
    {
      period.state = .partial
    }
    return period
  }

  /// Whether an entry satisfies its day by the default predicate (`PLAN.md` §6.6): an eligible
  /// entry with a value above zero, or a `done` or `partial` status, or no value at all.
  static func satisfies(_ reading: Reading) -> Bool {
    !reading.failed && !reading.foreignUnit && !reading.unknown
      && (reading.number.map { $0 > 0 } ?? true)
  }
}

extension GoalVersion.Comparator {
  /// The comparator with each target converted; nil when one does not convert.
  func converted(by convert: (Double) -> Double?) -> Self? {
    switch self {
    case .atLeast(let target): convert(target).map(Self.atLeast)
    case .atMost(let target): convert(target).map(Self.atMost)
    case .exactly(let target): convert(target).map(Self.exactly)
    case .between(let low, let high):
      convert(low).flatMap { low in convert(high).map { Self.between(low, $0) } }
    }
  }

  /// The credit of a value, from 0 to 1 (`PLAN.md` §6.5, Credit); a missing value earns none.
  func credit(_ value: Double?) -> Double {
    guard let value else { return 0 }
    func ratio(_ a: Double, _ b: Double) -> Double {
      let larger = Swift.max(abs(a), abs(b))
      return larger == 0 ? 1 : Swift.min(abs(a), abs(b)) / larger
    }
    switch self {
    case .atLeast(let target):
      return target <= 0 ? 1 : Swift.min(1, Swift.max(0, value / target))
    case .atMost(let target):
      if value <= target { return 1 }
      return target <= 0 ? 0 : target / value
    case .exactly(let target): return ratio(value, target)
    case .between(let low, let high):
      if value >= low && value <= high { return 1 }
      return ratio(value, value < low ? low : high)
    }
  }

  /// What is left before the target, as `JudgedPeriod.remaining` says.
  func remaining(_ value: Double?) -> Double? {
    let so = value ?? 0
    switch self {
    case .atLeast(let target): return Swift.max(0, target - so)
    case .atMost(let target), .exactly(let target): return target - so
    case .between: return nil
    }
  }

  /// The bound the value moves toward: the target, or a range's upper end.
  var target: Double {
    switch self {
    case .atLeast(let target), .atMost(let target), .exactly(let target): target
    case .between(_, let high): high
    }
  }
}
