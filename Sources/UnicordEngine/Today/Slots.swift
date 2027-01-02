import UnicordFormat

/// One `at` slot of a due day and the entry it took (`spec/engine/schedules.md`, Slots).
public struct Slot: Sendable, Equatable {
  /// A slot's state: matched `onTime`, `early` or `late`; unmatched `upcoming` until its window
  /// ends, then `overdue` while its day is open and `missed` once the day closes.
  public enum State: String, Sendable, Equatable, CaseIterable {
    case onTime, early, late, upcoming, overdue, missed
  }

  public var time: ClockTime
  /// The scheduled instant: in a spring gap the first instant after it, in an autumn overlap the
  /// earlier one.
  public var at: Instant
  public var state: State
  /// The entry the slot took.
  public var entry: DueRow.Place?
}

extension Formulas {
  /// The slots of `day` in clock order with their states as of now: none on a day the version in
  /// force does not make due, or when it writes no slots. Nil when the day's due or an entry's
  /// place cannot be judged: a `due` predicate that is uncertain, an eligible entry without a
  /// time, a partitioned tracker or a streak threshold written as a day predicate.
  public func slots(on day: Day) -> [Slot]? {
    slots(on: day, depth: 0)
  }

  func slots(on day: Day, depth: Int) -> [Slot]? {
    guard let schedule = rules.schedule, let version = schedule.version(on: day),
      !version.slots.isEmpty
    else { return [] }
    guard depth < 16, schedule.supported, rules.partition == nil,
      case .any = history.dueThreshold, let minutes = version.slotWindowMinutes,
      let due = version.due(on: day, evaluate: { dueValue($0, on: $1, depth: depth + 1) })
    else { return nil }
    guard due else { return [] }
    let window = minutes * 60_000
    let times = version.slots.map {
      boundary.resolve($0, offsetSeconds: nil, under: day).settled.milliseconds
    }
    // Each eligible entry by its instant, then by its place in the day.
    var entries: [(index: Int, at: Int)] = []
    for (index, reading) in (history.readings[day] ?? []).enumerated()
    where History.satisfies(reading) {
      guard let at = reading.instant else { return nil }
      entries.append((index, at))
    }
    entries.sort { $0.at != $1.at ? $0.at < $1.at : $0.index < $1.index }
    var taken: [Int?] = Array(repeating: nil, count: times.count)
    // The nearest of the unmatched slots `allowed` keeps; on a tie the earlier slot.
    func nearest(_ at: Int, _ allowed: (Int) -> Bool) -> Int? {
      times.indices.filter { taken[$0] == nil && allowed($0) }
        .min { abs(at - times[$0]) < abs(at - times[$1]) }
    }
    func inWindow(_ at: Int, _ slot: Int) -> Bool { abs(at - times[slot]) <= window }
    // An entry takes the unmatched slot whose window holds it; one in no window at all takes the
    // nearest unmatched slot once every entry in a window has its slot, and the rest are extra.
    for entry in entries {
      if let slot = nearest(entry.at, { inWindow(entry.at, $0) }) { taken[slot] = entry.index }
    }
    for entry in entries where !taken.contains(entry.index) {
      guard !times.indices.contains(where: { inWindow(entry.at, $0) }) else { continue }
      if let slot = nearest(entry.at, { _ in true }) { taken[slot] = entry.index }
    }
    let instants = Dictionary(entries.map { ($0.index, $0.at) }, uniquingKeysWith: { a, _ in a })
    return times.indices.map { slot in
      let time = times[slot]
      let state: Slot.State
      if let index = taken[slot], let at = instants[index] {
        state = inWindow(at, slot) ? .onTime : at < time ? .early : .late
      } else if day < history.today {
        state = .missed
      } else if day > history.today || now.milliseconds <= time + window {
        state = .upcoming
      } else {
        state = .overdue
      }
      return Slot(
        time: version.slots[slot], at: Instant(milliseconds: time), state: state,
        entry: taken[slot].map { DueRow.Place(day: day, index: $0) })
    }
  }

  /// Today's rows of a version with slots, one per slot of a due day: an unmatched slot is due
  /// until its window ends and overdue after it, and a matched one is done.
  func slotRows() -> [DueRow]? {
    slots(on: history.today)?.map { slot in
      let state: DueRow.State =
        switch slot.state {
        case .onTime, .early, .late: .done
        case .upcoming: .due
        case .overdue, .missed: .overdue
        }
      return DueRow(unit: history.today, state: state, entry: slot.entry, slot: slot)
    }
  }
}
