/// A reduced value: the number, or nil when it is missing, and whether something the reader could
/// not compute stands behind it.
public struct Reduced: Sendable, Equatable {
  public var number: Double?
  public var uncertain: Bool

  public init(number: Double?, uncertain: Bool = false) {
    self.number = number
    self.uncertain = uncertain
  }
}

/// Where the current period of a goal stands.
public struct GoalStanding: Sendable, Equatable {
  public enum State: String, Sendable, Equatable {
    case met, open, missed, uncertain
  }

  public var name: String
  /// Nil for a period this reader does not read.
  public var period: GoalVersion.Period?
  public var comparator: GoalVersion.Comparator?
  /// What the goal counts: the judged value, or entries, days or distinct values.
  public var measure: GoalVersion.Measure
  /// The judged path, as the goal names it.
  public var field: String?
  /// The unit of the judged value; nil for a count of entries, days or values.
  public var unit: String?
  /// Whether the judged value is a duration, in seconds.
  public var duration: Bool
  /// Whether the judged value counts the days a check was done.
  public var daysDone: Bool
  public var value: Double?
  /// How far the value is toward the target, from 0 to 1; nil when either is missing.
  public var fraction: Double?
  public var state: State
  /// The target in force, in the judged value's unit; a range's upper end.
  public var target: Double?
  /// What is left before the target while the period runs (`JudgedPeriod.remaining`).
  public var remaining: Double?
  /// The last day of the period judged; the period is still open until it ends.
  public var last: Day?

  public init(
    name: String, period: GoalVersion.Period?, comparator: GoalVersion.Comparator?,
    measure: GoalVersion.Measure = .value, field: String? = nil, unit: String? = nil,
    duration: Bool = false, daysDone: Bool = false, value: Double? = nil,
    fraction: Double? = nil, state: State
  ) {
    self.name = name
    self.period = period
    self.comparator = comparator
    self.measure = measure
    self.field = field
    self.unit = unit
    self.duration = duration
    self.daysDone = daysDone
    self.value = value
    self.fraction = fraction
    self.state = state
  }
}

/// Today's numbers for one tracker, from its readings: today's value, the goal of the current
/// period and the current streak. Pure: the day comes from the caller's clock and zone.
public enum TodayNumbers {
  /// One day's or period's readings reduced by the tracker's reducer. Without a value the result
  /// is missing, or zero once `closed` and the tracker's empty days are zero
  /// (`spec/engine/aggregation.md`, Days): an open today is never filled.
  public static func reduce(_ readings: [Reading], rules: TrackerRules, closed: Bool = false)
    -> Reduced
  {
    let uncertain = readings.contains { $0.foreignUnit || $0.unknown }
    guard let reducer = rules.reducer else { return Reduced(number: nil, uncertain: true) }
    let numbers = readings.compactMap(\.number)
    let empty: Double? = closed && rules.emptyZero ? 0 : nil
    let number: Double?
    switch reducer {
    case .sum: number = numbers.isEmpty ? nil : numbers.reduce(0, +)
    case .count:
      let count = rules.kind == .occurrence ? readings.count { !$0.failed } : numbers.count
      number = count == 0 ? nil : Double(count)
    case .last: number = numbers.last
    case .first: number = numbers.first
    case .mean: number = numbers.isEmpty ? nil : numbers.reduce(0, +) / Double(numbers.count)
    case .min: number = numbers.min()
    case .max: number = numbers.max()
    case .any: number = numbers.isEmpty ? nil : numbers.contains { $0 > 0 } ? 1 : 0
    case .unionDuration: number = union(readings)
    }
    // A sum past the largest finite number is no number to show.
    if let number, !number.isFinite { return Reduced(number: nil, uncertain: true) }
    return Reduced(number: number ?? empty, uncertain: uncertain)
  }

  /// Today's value: today's readings reduced, or for a stock whose partitions combine by
  /// `sum_of_lasts`, the sum of each partition's latest value at or before today.
  public static func today(rules: TrackerRules, readings: [Day: [Reading]], today: Day)
    -> Reduced
  {
    guard rules.partition != nil, rules.stock else {
      return reduce(readings[today] ?? [], rules: rules)
    }
    guard rules.sumOfLasts else { return Reduced(number: nil, uncertain: true) }
    return sumOfLasts(rules: rules, readings: readings, through: today)
  }

  /// The sum of each partition's latest value at or before `day`; an entry without the partition's
  /// value is in the partition `(none)`.
  static func sumOfLasts(rules: TrackerRules, readings: [Day: [Reading]], through day: Day)
    -> Reduced
  {
    var latest: [String: Double] = [:]
    var uncertain = false
    for date in readings.keys.sorted() where date <= day {
      for reading in readings[date] ?? [] {
        uncertain = uncertain || reading.foreignUnit || reading.unknown
        guard let number = reading.number else { continue }
        let partition = rules.partition.flatMap { reading.value(of: $0, rules) } ?? "(none)"
        latest[partition] = number
      }
    }
    guard !latest.isEmpty else { return Reduced(number: nil, uncertain: uncertain) }
    let total = latest.values.reduce(0, +)
    guard total.isFinite else { return Reduced(number: nil, uncertain: true) }
    return Reduced(number: total, uncertain: uncertain)
  }

  /// The length in seconds of the union of the sessions' spans, with untimed durations added;
  /// nil when no session has a length.
  static func union(_ readings: [Reading]) -> Double? {
    let spans = readings.compactMap(\.span).sorted { $0.lowerBound < $1.lowerBound }
    var total = 0
    var current: Range<Int>?
    for span in spans {
      if let open = current, span.lowerBound <= open.upperBound {
        current = open.lowerBound..<max(open.upperBound, span.upperBound)
      } else {
        total += current?.count ?? 0
        current = span
      }
    }
    total += current?.count ?? 0
    let untimed = readings.filter { $0.span == nil }.compactMap(\.number)
    guard !spans.isEmpty || !untimed.isEmpty else { return nil }
    return Double(total) / 1000 + untimed.reduce(0, +)
  }

  /// A goal version's value over `days`: its measure of the entries its filter and partitions
  /// keep. `closed` says the last day has ended.
  static func measure(
    _ version: GoalVersion, history: History, days: [Day], closed: Bool, depth: Int = 0
  ) -> (value: Reduced, judged: TrackerRules) {
    let rules = history.rules
    let readings = history.readings
    let judged = rules.judged(by: version.field)
    let uncertain = Reduced(number: nil, uncertain: true)
    // A partitioned tracker judges each value apart unless the goal pools them or names some.
    let perPartition = rules.partition != nil && !version.pooled && version.partitions == nil
    guard !version.unsupported, !perPartition, version.filter?.computable(rules) != false else {
      return (uncertain, judged)
    }
    func kept(_ reading: Reading) -> Bool {
      if let filter = version.filter, !filter.holds(reading, rules) { return false }
      if let partitions = version.partitions, let name = rules.partition {
        guard let value = reading.value(of: name, rules), partitions.contains(value) else {
          return false
        }
      }
      return true
    }
    let reread = judged == rules ? nil : judged
    var byDay: [Day: [Reading]] = [:]
    for day in days {
      let all = readings[day] ?? []
      byDay[day] = all.filter(kept).map { reread.map($0.reading(by:)) ?? $0 }
    }
    let flat = days.flatMap { byDay[$0] ?? [] }
    switch version.measure {
    case .entries?:
      return (Reduced(number: Double(flat.count { !$0.failed })), judged)
    case .days?:
      let counted = countDays(
        version, history: history, days: days, closed: closed, depth: depth, kept: kept)
      return (counted.map { Reduced(number: Double($0)) } ?? uncertain, judged)
    case .distinct?:
      guard let field = version.field else { return (uncertain, judged) }
      let values = Set(flat.filter { !$0.failed }.compactMap { $0.value(of: field, rules) })
      return (Reduced(number: Double(values.count)), judged)
    case .value?:
      break
    case .slope?, .minGap?, nil:
      return (uncertain, judged)
    }
    guard let last = days.last, let firstDay = days.first else { return (uncertain, judged) }
    if judged.stock {
      // A stock's period value is its last observation, partitions summed by their latest.
      if judged.partition == nil {
        let numbers = days.compactMap { reduce(byDay[$0] ?? [], rules: judged).number }
        let anyUncertain = flat.contains { $0.foreignUnit || $0.unknown }
        return (Reduced(number: numbers.last, uncertain: anyUncertain), judged)
      }
      guard judged.sumOfLasts else { return (uncertain, judged) }
      var all = byDay
      for (day, earlier) in readings where day < firstDay {
        all[day] = earlier.filter(kept).map { reread.map($0.reading(by:)) ?? $0 }
      }
      return (sumOfLasts(rules: judged, readings: all, through: last), judged)
    }
    // Every day of the period has ended but an open today.
    let reduced = days.map { day in
      reduce(byDay[day] ?? [], rules: judged, closed: closed || day != last)
    }
    if days.count == 1 { return (reduced[0], judged) }
    let anyUncertain = reduced.contains { $0.uncertain }
    if judged.periodReducer != nil {
      // A pipeline combines the days' values by its period level.
      let values = days.map { day in (byDay[day] ?? []).count { $0.number != nil } }
      let number = judged.combine(zip(reduced, values).map { ($0.number, $1) })
      return (Reduced(number: number, uncertain: anyUncertain), judged)
    }
    switch judged.reducer {
    case .any?:
      let done = reduced.count { $0.number == 1 }
      let any = reduced.contains { $0.number != nil }
      return (Reduced(number: any ? Double(done) : nil, uncertain: anyUncertain), judged)
    case .unionDuration?:
      let numbers = reduced.compactMap(\.number)
      return (
        Reduced(number: numbers.isEmpty ? nil : numbers.reduce(0, +), uncertain: anyUncertain),
        judged
      )
    default:
      return (reduce(flat, rules: judged, closed: closed || days.count > 1), judged)
    }
  }

  /// The days `measure: days` counts (`spec/engine/schedules.md`, Goals that count days): those on
  /// which the goal `days_meeting` names is met, those meeting its day predicate, or those with an
  /// eligible entry. Nil when a day's judgement is uncertain.
  static func countDays(
    _ version: GoalVersion, history: History, days: [Day], closed: Bool, depth: Int,
    kept: (Reading) -> Bool
  ) -> Int? {
    let rules = history.rules
    func isClosed(_ day: Day) -> Bool { closed || day != days.last }
    switch version.daysMeeting {
    case nil:
      return days.count { day in (history.readings[day] ?? []).contains { kept($0) && !$0.failed } }
    case .goal(let name)?:
      // The goal named judges days, one level deep, so two goals never judge each other.
      guard depth == 0, let other = rules.goals.first(where: { $0.name == name }) else {
        return nil
      }
      var met = 0
      for day in days {
        guard let inForce = other.version(on: day) else { continue }
        guard inForce.period == .day, let comparator = inForce.comparator else { return nil }
        let (value, judged) = measure(
          inForce, history: history, days: [day], closed: isClosed(day), depth: depth + 1)
        if value.uncertain { return nil }
        var bound = comparator
        if inForce.measure == .value || inForce.measure == nil, let unit = inForce.targetUnit,
          unit != judged.unit
        {
          guard let target = judged.unit,
            let converted = comparator.converted(by: {
              judged.units.convert($0, from: unit, to: target)
            })
          else { return nil }
          bound = converted
        }
        if inForce.tapers, case .atMost(let target) = bound {
          let whole =
            inForce.measure != .value && inForce.measure != nil || judged.kind == .count
            || judged.kind == .occurrence
          guard
            let limit = history.tapered(
              target, inForce, DaySpan(ordered: day, day), judged: judged, whole: whole)
          else { return nil }
          bound = limit
        }
        if judge(value.number, bound, closed: isClosed(day)) == .met { met += 1 }
      }
      return met
    case .predicate(let predicate)?:
      let judged = rules.judged(by: predicate.path)
      let reread = judged == rules ? nil : judged
      var met = 0
      for day in days {
        let dayReadings = (history.readings[day] ?? []).filter(kept).map {
          reread.map($0.reading(by:)) ?? $0
        }
        let value = reduce(dayReadings, rules: judged, closed: isClosed(day))
        if value.uncertain { return nil }
        guard let holds = predicate.holds(value.number, unit: judged.unit, units: judged.units)
        else { return nil }
        if holds { met += 1 }
      }
      return met
    }
  }

  /// The goal shown for today: the first whose version in force judges a day, else a week, else
  /// any other period.
  public static func goal(
    rules: TrackerRules, readings: [Day: [Reading]], today: Day,
    settings: JudgementSettings = .defaults
  ) -> GoalStanding? {
    shown(goals(rules: rules, readings: readings, today: today, settings: settings))
  }

  /// The goal a glance shows first: the first that judges a day, else a week, else any other.
  public static func shown(_ standings: [GoalStanding]) -> GoalStanding? {
    standings.first { $0.period == .day } ?? standings.first { $0.period == .week }
      ?? standings.first
  }

  /// Every goal in force today, in the order the file writes them, each judged for the period
  /// that holds today. A goal whose `field` names a day metric evaluates it at `now` across the
  /// day `boundary` draws, and is uncertain without them.
  public static func goals(
    rules: TrackerRules, readings: [Day: [Reading]], today: Day,
    settings: JudgementSettings = .defaults, boundary: DayBoundary? = nil, now: Instant? = nil
  ) -> [GoalStanding] {
    let history = History(
      rules: rules, readings: readings, today: today, settings: settings, boundary: boundary,
      now: now)
    return rules.goals.compactMap { goal in
      guard let version = goal.version(on: today) else { return nil }
      guard let period = history.current(goal) else {
        return GoalStanding(
          name: goal.name, period: version.period, comparator: version.comparator,
          measure: version.measure ?? .value, field: version.field, state: .uncertain)
      }
      return GoalStanding(goal.name, period, version: version)
    }
  }

  /// Met, open or missed. Inside an open period an `at_least` goal is met once reached, and every
  /// other comparator is met only when the period closes (`PLAN.md` §6, judgement states); past
  /// its bound it is missed at once. A closed period without a value is missed.
  static func judge(_ value: Double?, _ comparator: GoalVersion.Comparator, closed: Bool)
    -> GoalStanding.State
  {
    guard let value else { return closed ? .missed : .open }
    let within: GoalStanding.State = closed ? .met : .open
    let short: GoalStanding.State = closed ? .missed : .open
    switch comparator {
    case .atLeast(let target): return value >= target ? .met : short
    case .atMost(let target): return value <= target ? within : .missed
    case .exactly(let target): return value == target ? within : value > target ? .missed : short
    case .between(let low, let high):
      return value > high ? .missed : value >= low ? within : short
    }
  }

  /// The current streak, as `streakRuns` counts it; nil when the tracker keeps no streak or keeps
  /// one this reader does not compute.
  public static func streak(
    rules: TrackerRules, readings: [Day: [Reading]], today: Day,
    settings: JudgementSettings = .defaults
  ) -> Int? {
    History(rules: rules, readings: readings, today: today, settings: settings).streak()?.current
  }
}

extension GoalStanding {
  /// The standing of a goal's current period as judged.
  init(_ name: String, _ period: JudgedPeriod, version: GoalVersion) {
    let state: State =
      switch period.state {
      case .met: .met
      // A partial period is closed, and the period holding today never is.
      case .missed, .partial: .missed
      case .open, .notJudged: .open
      case .uncertain, .beforeStart, .future: .uncertain
      }
    self.init(
      name: name, period: version.period, comparator: period.comparator ?? version.comparator,
      measure: version.measure ?? .value, field: version.field,
      unit: period.unit,
      duration: period.duration, daysDone: period.daysDone, value: period.value, fraction: nil,
      state: state)
    last = period.last
    guard state != .uncertain, let comparator = period.comparator else { return }
    target = comparator.target
    remaining = period.remaining
    fraction = period.value.map { value in
      let target = comparator.target
      return target > 0 ? Swift.min(1, Swift.max(0, value / target)) : (value > 0 ? 1 : 0)
    }
  }
}
