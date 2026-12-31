import UnicordFormat

/// A tracker's streak (`PLAN.md` §6.7; `spec/engine/schedules.md`, Streak units): each unit from
/// the tracker's start to today with its state, the run alive today, the longest run and every
/// earlier run, which a miss ends but never erases.
public struct StreakResult: Sendable, Equatable {
  public enum State: String, Sendable, Equatable {
    case satisfied, bonus, skipped, excused, missed, forgiven, awaiting, open
    /// A miss a freeze of its period kept in the run.
    case frozen
    /// Transparent: not due, paused, `na`, before the schedule or goal starts, not judged, or
    /// judged on values this reader could not compute.
    case notDue, paused, na, beforeStart, notJudged, uncertain
  }

  public struct Unit: Sendable, Equatable {
    public var first: Day
    public var last: Day
    public var state: State
    /// Satisfied only by entries recorded after the unit ended (`judgement.backfills_in_streaks`).
    public var addedLater: Bool
  }

  public struct Run: Sendable, Equatable {
    public var first: Day
    public var last: Day
    /// The units that added to it: satisfied ones, and skipped or excused ones that extend.
    public var length: Int
  }

  /// A day, a week or a month; a day for intervals, the days their units span.
  public var unit: Period
  /// Each unit is one interval of an `after_last` schedule.
  public var interval: Bool
  public var current: Int
  public var longest: Int
  public var units: [Unit]
  /// Every run in time order, the one alive today last when there is one.
  public var runs: [Run]
}

extension History {
  /// The tracker's streak; nil when it keeps none, or keeps one this reader does not compute:
  /// earned freezes, a schedule family or threshold it does not evaluate, a goal of another period
  /// than the unit, or a `due` predicate, which `Formulas.streak()` judges.
  public func streak() -> StreakResult? {
    streak(judging: { _, _ in nil })
  }

  /// The streak, a `due` predicate judged on each day by `judging`.
  func streak(judging: (Expression, Day) -> FormulaValue?) -> StreakResult? {
    guard let streak = rules.streak, streak.supported, let threshold = streak.threshold else {
      return nil
    }
    var history = self
    if settings.backfillsInStreaks == .ignore {
      history.readings = readings.mapValues { $0.filter { !$0.backfill } }
    }
    // A schedule decides the unit; a written unit that contradicts it gives way to it.
    let unit: Period
    var dueDays: DueDays?
    var onTimeDays: DueDays?
    var onTime = history
    onTime.readings = history.readings.mapValues { $0.filter { !$0.backfill } }
    if let schedule = rules.schedule {
      // Whether a day of slots is satisfied when some of its slots are is not judged here.
      guard schedule.supported, schedule.versions.allSatisfy(\.slots.isEmpty) else { return nil }
      if schedule.intervals {
        guard streak.goal == nil else { return nil }
        return history.intervalStreak(schedule, streak: streak, threshold: threshold)
      }
      guard let natural = schedule.unit else { return nil }
      unit = natural
      if natural == .day {
        guard let days = history.dueDays(schedule, threshold: threshold, judging: judging),
          let onTimeOnes = onTime.dueDays(schedule, threshold: threshold, judging: judging)
        else { return nil }
        dueDays = days
        onTimeDays = onTimeOnes
      }
    } else {
      unit = streak.unit ?? .day
    }
    var goal: Goal?
    if case .goal(let name) = threshold {
      guard let named = rules.goals.first(where: { $0.name == name }),
        named.versions.allSatisfy({ version in
          version.period == .calendar(unit) && !version.unsupported && version.comparator != nil
            && (rules.partition == nil || version.pooled || version.partitions != nil)
        })
      else { return nil }
      goal = named
    }
    let origin = [rules.created, history.readings.keys.min()].compactMap { $0 }.min() ?? today
    let calendar = PeriodCalendar(
      weekStart: rules.weekStart ?? settings.weekStartsOn,
      yearStart: rules.yearStart ?? .januaryFirst)
    var units: [StreakResult.Unit] = []
    var day = Swift.min(origin, today)
    while day <= today, let span = calendar.span(of: unit, containing: day) {
      guard
        var state = history.state(
          of: span, unit: unit, threshold: threshold, goal: goal, streak: streak,
          dueDays: dueDays, judging: judging)
      else { return nil }
      var addedLater = false
      if state == .satisfied, settings.backfillsInStreaks == .countMarked {
        let without = onTime.state(
          of: span, unit: unit, threshold: threshold, goal: goal, streak: streak,
          dueDays: onTimeDays, judging: judging)
        addedLater = without != .satisfied
      }
      if state == .missed, span.last >= today { state = .open }
      units.append(.init(first: span.first, last: span.last, state: state, addedLater: addedLater))
      day = span.last.adding(days: 1)
    }
    return Self.runs(units, unit: unit, streak: streak, calendar: calendar)
  }

  /// Runs through the units in time order, forgiving, freezing and breaking as `PLAN.md` §6.7
  /// orders it. A freeze belongs to the calendar period holding the missed unit's first day.
  static func runs(
    _ units: [StreakResult.Unit], unit: Period, streak: Streak, calendar: PeriodCalendar,
    interval: Bool = false
  ) -> StreakResult {
    var units = units
    var runs: [StreakResult.Run] = []
    var alive: StreakResult.Run?
    var previousSatisfied = false
    // Freezes spent, by the first day of the period that granted them.
    var spent: [Day: Int] = [:]
    func freeze(_ unit: StreakResult.Unit) -> Bool {
      guard alive != nil, let freezes = streak.freezes,
        let period = calendar.span(of: freezes.per, containing: unit.first),
        spent[period.first, default: 0] < freezes.count
      else { return false }
      spent[period.first, default: 0] += 1
      return true
    }
    func add(_ unit: StreakResult.Unit) {
      if var run = alive {
        run.last = unit.last
        run.length += 1
        alive = run
      } else {
        alive = .init(first: unit.first, last: unit.last, length: 1)
      }
      previousSatisfied = true
    }
    func breakRun() {
      if let run = alive { runs.append(run) }
      alive = nil
      previousSatisfied = false
    }
    for index in units.indices {
      switch units[index].state {
      case .satisfied: add(units[index])
      case .skipped, .excused:
        let counting = units[index].state == .skipped ? streak.skip : streak.excused
        switch counting {
        case .pause: break
        case .extend: add(units[index])
        case .break: breakRun()
        }
      case .missed:
        // A miss right after a satisfied unit is forgiven once, else a freeze left in its period
        // keeps the run alive; either keeps it adding nothing. Without a run there is none to keep.
        if streak.neverMissTwice, previousSatisfied {
          units[index].state = .forgiven
          previousSatisfied = false
        } else if freeze(units[index]) {
          units[index].state = .frozen
          previousSatisfied = false
        } else {
          breakRun()
        }
      case .bonus, .forgiven, .frozen, .awaiting, .open, .notDue, .paused, .na, .beforeStart,
        .notJudged,
        .uncertain:
        break
      }
    }
    let current = alive?.length ?? 0
    if let alive { runs.append(alive) }
    return StreakResult(
      unit: unit, interval: interval, current: current, longest: runs.map(\.length).max() ?? 0,
      units: units, runs: runs)
  }

  /// One unit's state before forgiveness; nil when the threshold cannot be judged at all.
  func state(
    of span: DaySpan, unit: Period, threshold: Streak.Threshold, goal: Goal?, streak: Streak,
    dueDays: DueDays?, judging: (Expression, Day) -> FormulaValue?
  ) -> StreakResult.State? {
    var closed = span.last < today
    // The last day the unit may still be met on: its own, or the day before its window closes.
    var lastOpen = span.last
    let days = (0...span.first.days(to: Swift.min(span.last, today))).map {
      span.first.adding(days: $0)
    }
    var quota: Int?
    var firstPartial = false
    if let schedule = rules.schedule {
      if let version = schedule.version(on: span.first) {
        if days.allSatisfy({ day in version.paused.contains { $0.contains(day) } }) {
          return .paused
        }
        switch version.family {
        case .days, .everyDays, .predicate:
          guard let due = version.due(on: span.first, evaluate: judging) else { return .uncertain }
          if !due {
            if dueDays?.lent.contains(span.first) == true { return .notDue }
            return satisfied(days, threshold: threshold) == true ? .bonus : .notDue
          }
          if let open = dueDays?.units[span.first] {
            if let closes = open.closes {
              lastOpen = closes.adding(days: -1)
              closed = closes <= today
            } else {
              closed = false
            }
          }
        case .quota(let count, _): quota = count
        case .interval: return nil
        }
      } else if let first = schedule.versions.first, span.contains(first.from),
        case .quota(let count, _) = first.family
      {
        quota = count
        firstPartial = true
      } else {
        return .beforeStart
      }
    }
    let met: Bool?
    if let goal {
      let period = judge(goal, span)
      switch period.state {
      case .met: met = true
      case .missed, .partial: met = false
      case .open: met = false
      case .uncertain: return .uncertain
      case .notJudged: return .notJudged
      case .beforeStart, .future: return .beforeStart
      }
    } else if let quota {
      // A skipped or excused day that pauses is not due, so the quota asks at most for the days
      // left; one that extends counts as done, and one that breaks stays due and undone.
      var done = 0
      var paused = 0
      for day in days {
        if satisfied([day], threshold: threshold) == true {
          done += 1
          continue
        }
        let statuses = Set((readings[day] ?? []).compactMap(\.status))
        let counting =
          statuses.contains("skipped")
          ? streak.skip : statuses.contains("excused") ? streak.excused : nil
        switch counting {
        case .pause?: paused += 1
        case .extend?: done += 1
        case .break?, nil: break
        }
      }
      let needed = Swift.min(quota, span.count - paused)
      met = needed > 0 && done >= needed
    } else if dueDays?.units[span.first]?.metOn != nil {
      met = true
    } else {
      met = satisfied(days, threshold: threshold)
    }
    guard let met else { return .uncertain }
    if met {
      return firstPartial && closed && settings.firstPartialPeriod == .notJudged
        ? .notJudged : .satisfied
    }
    if firstPartial, closed, settings.firstPartialPeriod == .notJudged { return .notJudged }
    // A unit whose every day holds a skipped or excused entry takes that status.
    let statuses = days.map { day in Set((readings[day] ?? []).compactMap(\.status)) }
    if !statuses.isEmpty, statuses.allSatisfy({ $0.contains("skipped") || $0.contains("excused") })
    {
      return statuses.contains { $0.contains("skipped") } ? .skipped : .excused
    }
    if !statuses.isEmpty, statuses.allSatisfy({ $0.contains("na") }) { return .na }
    // A unit past its day whose window is still open is due or overdue: awaiting.
    guard closed else { return span.last < today ? .awaiting : .open }
    if lastOpen.days(to: today) <= streak.graceDays { return .awaiting }
    return .missed
  }

  /// Whether any of `days` meets the threshold; nil when a day's value cannot be judged.
  func satisfied(_ days: [Day], threshold: Streak.Threshold) -> Bool? {
    switch threshold {
    case .any, .goal:
      return days.contains { day in (readings[day] ?? []).contains(where: Self.satisfies) }
    case .predicate(let predicate):
      let judged = rules.judged(by: predicate.path)
      let reread = judged == rules ? nil : judged
      var any = false
      for day in days {
        let dayReadings = (readings[day] ?? []).map { reread.map($0.reading(by:)) ?? $0 }
        let value = TodayNumbers.reduce(dayReadings, rules: judged, closed: day != today)
        if value.uncertain { return nil }
        guard let holds = predicate.holds(value.number, unit: judged.unit, units: judged.units)
        else { return nil }
        any = any || holds
      }
      return any
    }
  }
}
