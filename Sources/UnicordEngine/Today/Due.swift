import UnicordFormat

/// One row of a tracker's Today list (`spec/engine/schedules.md`, Today states): a unit due,
/// overdue, due soon or done today, or one slot of today on a version with `at` slots.
public struct DueRow: Sendable, Equatable {
  public enum State: String, Sendable, Equatable, CaseIterable {
    case overdue, due, dueSoon, done
  }

  /// Where an entry is: the logical day it is filed under and its place among that day's entries,
  /// from 0.
  public struct Place: Sendable, Equatable {
    public var day: Day
    public var index: Int
  }

  /// The unit's first day: a fixed-day unit's or an interval's due day, a quota period's first day.
  public var unit: Day
  public var state: State
  /// The entry that satisfied or met the unit, on a row that is done.
  public var entry: Place?
  /// The slot the row stands for, with its own state, on a version with `at` slots.
  public var slot: Slot? = nil
}

/// A fixed-day schedule's due days through today: the day each was met on and the day it closed,
/// and the days not due whose entry met an earlier unit (`schedules.md`, Due windows).
struct DueDays {
  struct Unit {
    var metOn: Day?
    /// The first day it is closed on; nil while it is still open today.
    var closes: Day?
    /// Whether its own day's entries could not be judged.
    var uncertain: Bool
  }

  var units: [Day: Unit] = [:]
  var lent: Set<Day> = []
}

extension History {
  /// The due days of a fixed-day schedule through today; nil when a day's due cannot be judged.
  func dueDays(
    _ schedule: Schedule, threshold: Streak.Threshold,
    judging: (Expression, Day) -> FormulaValue?
  ) -> DueDays? {
    var result = DueDays()
    guard var day = schedule.versions.first?.from else { return result }
    // Due days neither met nor closed, oldest first.
    var open: [Day] = []
    while day <= today {
      var still: [Day] = []
      for unit in open {
        // A unit closes at the end of its day, or with a window at its version's first due day
        // after the window.
        var closes = day > unit
        if let version = schedule.version(on: unit), let window = version.window {
          closes = false
          if day > unit.adding(days: window) {
            guard let due = version.due(on: day, evaluate: judging) else { return nil }
            closes = due
          }
        }
        if closes { result.units[unit]?.closes = day } else { still.append(unit) }
      }
      open = still
      if let version = schedule.version(on: day) {
        guard let due = version.due(on: day, evaluate: judging) else { return nil }
        let met = satisfied([day], threshold: threshold)
        if due {
          result.units[day] = .init(
            metOn: met == true ? day : nil, closes: nil, uncertain: met == nil)
          if met == false { open.append(day) }
        } else if met == true, !open.isEmpty {
          // An entry on a day not due meets the oldest open unit.
          result.units[open.removeFirst()]?.metOn = day
          result.lent.insert(day)
        }
      }
      day = day.adding(days: 1)
    }
    return result
  }

  /// An interval schedule's streak: one unit from the day after each satisfying entry to the next
  /// (`schedules.md`, Streak units); nil for a sub-day interval or a version with `paused`.
  func intervalStreak(_ schedule: Schedule, streak: Streak, threshold: Streak.Threshold)
    -> StreakResult?
  {
    guard let first = schedule.versions.first?.from,
      schedule.versions.allSatisfy({ $0.paused.isEmpty })
    else { return nil }
    func every(from day: Day) -> (days: Int, window: Int)? {
      guard let version = schedule.version(on: day),
        case .interval(.days(let days)) = version.family
      else { return nil }
      return (days, version.window ?? 0)
    }
    guard var rule = every(from: first) else { return nil }
    var units: [StreakResult.Unit] = []
    var start = first
    var due = first
    var day = first
    while day <= today {
      guard let met = satisfied([day], threshold: threshold) else { return nil }
      if met {
        let late = day > due.adding(days: rule.window + streak.graceDays)
        let kept = (readings[day] ?? []).filter(Self.satisfies)
        let addedLater =
          !late && settings.backfillsInStreaks == .countMarked && kept.allSatisfy(\.backfill)
        units.append(
          .init(first: start, last: day, state: late ? .missed : .satisfied, addedLater: addedLater)
        )
        start = day.adding(days: 1)
        guard let next = every(from: start) else { return nil }
        rule = next
        due = day.adding(days: rule.days)
      }
      day = day.adding(days: 1)
    }
    if start <= today {
      let open = due.adding(days: rule.window)
      let state: StreakResult.State =
        today <= open
        ? .open : today <= open.adding(days: streak.graceDays) ? .awaiting : .missed
      units.append(.init(first: start, last: today, state: state, addedLater: false))
    }
    return Self.runs(units, unit: .day, streak: streak, calendar: calendar(nil), interval: true)
  }

  /// What satisfies a due unit: the streak's day predicate when it writes one, else the default.
  var dueThreshold: Streak.Threshold {
    if case .predicate(let predicate)? = rules.streak?.threshold { return .predicate(predicate) }
    return .any
  }

  /// The first entry of `day` that satisfies its day, or the last one.
  func place(on day: Day, last: Bool = false) -> DueRow.Place? {
    let all = readings[day] ?? []
    let index = last ? all.lastIndex(where: Self.satisfies) : all.firstIndex(where: Self.satisfies)
    return index.map { DueRow.Place(day: day, index: $0) }
  }
}

extension Formulas {
  /// The tracker's Today rows in their order (`spec/engine/schedules.md`, Today states): none for
  /// a tracker without a schedule; nil when its schedule, or a day it reads, is one this reader
  /// does not judge, or the tracker is partitioned.
  public func due() -> [DueRow]? {
    guard let schedule = rules.schedule else { return [] }
    guard schedule.supported, rules.partition == nil else { return nil }
    guard let version = schedule.version(on: history.today) else { return [] }
    let rows: [DueRow]?
    switch version.family {
    case _ where !version.slots.isEmpty: rows = slotRows()
    case .days, .everyDays, .predicate: rows = fixedDayRows(schedule)
    case .quota(let count, let per): rows = quotaRows(version, count: count, per: per)
    case .interval(let interval): rows = intervalRows(schedule, interval)
    }
    let order = DueRow.State.allCases
    func rank(_ row: DueRow) -> Int { order.firstIndex(of: row.state) ?? order.count }
    return rows?.sorted { a, b in
      if rank(a) != rank(b) { return rank(a) < rank(b) }
      if a.unit != b.unit { return a.unit < b.unit }
      return (a.slot?.time.seconds ?? 0) < (b.slot?.time.seconds ?? 0)
    }
  }

  /// The tracker's streak, a `due` predicate judged at each day.
  public func streak() -> StreakResult? {
    history.streak(judging: dueValue)
  }

  /// A `due` predicate's value on `day`, `d` bound to it; nil when it is uncertain.
  func dueValue(_ expression: Expression, on day: Day) -> FormulaValue? {
    dueValue(expression, on: day, depth: 0)
  }

  func dueValue(_ expression: Expression, on day: Day, depth: Int) -> FormulaValue? {
    var scope = Scope(level: .day(day), depth: depth)
    scope.bound["d"] = .date(day)
    let value = evaluate(expression, scope)
    return value == .uncertain ? nil : value
  }

  private func fixedDayRows(_ schedule: Schedule) -> [DueRow]? {
    let today = history.today
    guard
      let walk = history.dueDays(schedule, threshold: history.dueThreshold, judging: dueValue)
    else { return nil }
    var rows: [DueRow] = []
    for (day, unit) in walk.units where day <= today {
      if unit.metOn == today {
        rows.append(DueRow(unit: day, state: .done, entry: history.place(on: today)))
      } else if unit.metOn == nil, unit.closes == nil {
        if unit.uncertain { return nil }
        let window = schedule.version(on: day)?.window ?? 0
        let state: DueRow.State = today <= day.adding(days: window) ? .due : .overdue
        rows.append(DueRow(unit: day, state: state))
      }
    }
    return rows
  }

  private func quotaRows(_ version: Schedule.Version, count: Int, per: Period) -> [DueRow]? {
    let today = history.today
    guard let span = history.calendar(nil).span(of: per, containing: today) else { return nil }
    let first = Swift.max(span.first, version.from)
    let threshold = history.dueThreshold
    let days = (0...first.days(to: span.last)).map { first.adding(days: $0) }
    let paused = Set(days.filter { day in version.paused.contains { $0.contains(day) } })
    // Paused days are not due, so the quota asks at most for the days left.
    let needed = Swift.min(count, days.count - paused.count)
    guard needed > 0 else { return [] }
    var done = 0
    for day in days where day <= today && !paused.contains(day) {
      guard let met = history.satisfied([day], threshold: threshold) else { return nil }
      if met {
        done += 1
        if done == needed {
          return [DueRow(unit: first, state: .done, entry: history.place(on: day))]
        }
      }
    }
    let overdue = version.window.map { first.days(to: today) >= $0 } ?? false
    return [DueRow(unit: first, state: overdue ? .overdue : .due)]
  }

  private func intervalRows(_ schedule: Schedule, _ interval: Schedule.Interval) -> [DueRow]? {
    let today = history.today
    guard let first = schedule.versions.first?.from,
      let current = schedule.version(on: today),
      !current.paused.contains(where: { $0.contains(today) })
    else { return [] }
    let threshold = history.dueThreshold
    var last: Day?
    var day = today
    while day >= first {
      guard let met = history.satisfied([day], threshold: threshold) else { return nil }
      if met {
        last = day
        break
      }
      day = day.adding(days: -1)
    }
    // The version in force on the unit's first day sets its interval and window.
    guard let version = schedule.version(on: last.map { $0.adding(days: 1) } ?? first),
      case .interval(let rule) = version.family
    else { return nil }
    let dueDay: Day
    let dueNow: Bool
    switch (rule, last) {
    case (.days(let days), let last?):
      dueDay = last.adding(days: days)
      dueNow = today >= dueDay
    case (.seconds(let seconds), let last?):
      guard let place = history.place(on: last, last: true),
        let instant = history.readings[last]?[place.index].instant
      else { return nil }
      let at = Instant(milliseconds: instant + seconds * 1000)
      dueDay = boundary.day(containing: at)
      dueNow = now >= at
    case (_, nil):
      dueDay = first
      dueNow = true
    }
    if !dueNow {
      if last == today {
        return [DueRow(unit: today, state: .done, entry: history.place(on: today, last: true))]
      }
      return today.days(to: dueDay) <= 2 ? [DueRow(unit: dueDay, state: .dueSoon)] : []
    }
    let open = dueDay.adding(days: version.window ?? 0)
    return [DueRow(unit: dueDay, state: today <= open ? .due : .overdue)]
  }
}
