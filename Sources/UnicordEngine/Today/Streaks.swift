/// A tracker's streak (`PLAN.md` §6.7; `spec/engine/schedules.md`, Streak units): each unit from
/// the tracker's start to today with its state, the run alive today, the longest run and every
/// earlier run, which a miss ends but never erases.
public struct StreakResult: Sendable, Equatable {
  public enum State: String, Sendable, Equatable {
    case satisfied, bonus, skipped, excused, missed, forgiven, awaiting, open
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

  /// A day, a week or a month.
  public var unit: Period
  public var current: Int
  public var longest: Int
  public var units: [Unit]
  /// Every run in time order, the one alive today last when there is one.
  public var runs: [Run]
}

extension History {
  /// The tracker's streak; nil when it keeps none, or keeps one this reader does not compute: a
  /// freeze, a schedule family or threshold it does not evaluate, or a goal of another period
  /// than the unit.
  public func streak() -> StreakResult? {
    guard let streak = rules.streak, streak.supported, let threshold = streak.threshold else {
      return nil
    }
    // A schedule decides the unit; a written unit that contradicts it gives way to it.
    let unit: Period
    if let schedule = rules.schedule {
      guard schedule.supported, let natural = schedule.unit else { return nil }
      unit = natural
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
    var history = self
    if settings.backfillsInStreaks == .ignore {
      history.readings = readings.mapValues { $0.filter { !$0.backfill } }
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
          of: span, unit: unit, threshold: threshold, goal: goal, streak: streak)
      else { return nil }
      var addedLater = false
      if state == .satisfied, settings.backfillsInStreaks == .countMarked {
        var onTime = history
        onTime.readings = history.readings.mapValues { $0.filter { !$0.backfill } }
        let without = onTime.state(
          of: span, unit: unit, threshold: threshold, goal: goal, streak: streak)
        addedLater = without != .satisfied
      }
      if state == .missed, span.last >= today { state = .open }
      units.append(.init(first: span.first, last: span.last, state: state, addedLater: addedLater))
      day = span.last.adding(days: 1)
    }
    return Self.runs(units, unit: unit, streak: streak)
  }

  /// Runs through the units in time order, forgiving and breaking as `PLAN.md` §6.7 orders it.
  static func runs(_ units: [StreakResult.Unit], unit: Period, streak: Streak) -> StreakResult {
    var units = units
    var runs: [StreakResult.Run] = []
    var alive: StreakResult.Run?
    var previousSatisfied = false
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
        // A miss right after a satisfied unit is forgiven once; it keeps the run, adding nothing.
        if streak.neverMissTwice, previousSatisfied {
          units[index].state = .forgiven
          previousSatisfied = false
        } else {
          breakRun()
        }
      case .bonus, .forgiven, .awaiting, .open, .notDue, .paused, .na, .beforeStart, .notJudged,
        .uncertain:
        break
      }
    }
    let current = alive?.length ?? 0
    if let alive { runs.append(alive) }
    return StreakResult(
      unit: unit, current: current, longest: runs.map(\.length).max() ?? 0, units: units,
      runs: runs)
  }

  /// One unit's state before forgiveness; nil when the threshold cannot be judged at all.
  func state(
    of span: DaySpan, unit: Period, threshold: Streak.Threshold, goal: Goal?, streak: Streak
  ) -> StreakResult.State? {
    let closed = span.last < today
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
        case .days(let weekdays):
          if let weekdays, !weekdays.contains(span.first.weekday) {
            return satisfied(days, threshold: threshold) == true ? .bonus : .notDue
          }
        case .quota(let count, _): quota = count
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
      case .missed: met = false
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
    guard closed else { return .open }
    if span.last.days(to: today) <= streak.graceDays { return .awaiting }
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
