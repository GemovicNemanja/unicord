import UnicordFormat

import func Foundation.pow

extension Formulas {
  /// A call to a function of `spec/format/functions.json` this evaluator computes; any other call
  /// is uncertain.
  func call(_ name: String, _ arguments: [Expression.Argument], _ scope: Scope) -> FormulaValue {
    let positional = arguments.filter { $0.label == nil }.map(\.value)
    func keyword(_ label: String) -> Expression? {
      arguments.first { $0.label == label }?.value
    }
    func at(_ index: Int) -> FormulaValue {
      index < positional.count ? evaluate(positional[index], scope) : .uncertain
    }
    switch (name, positional.count) {
    case ("if", 3):
      switch at(0) {
      case .bool(true): return at(1)
      case .bool(false), .null: return at(2)
      default: return .uncertain
      }
    case ("coalesce", 1...):
      for index in positional.indices {
        let value = at(index)
        if value != .null { return value }
      }
      return .null
    case ("case", 2...):
      // Arms compare by `==`, so a null arm matches a missing value (`evaluation.md`).
      let subject = at(0)
      if subject == .uncertain { return .uncertain }
      var index = 1
      while index + 1 < positional.count {
        let arm = at(index)
        if arm == .uncertain { return .uncertain }
        if compare(subject, arm).map({ $0 == 0 }) ?? (subject == arm) { return at(index + 1) }
        index += 2
      }
      return index < positional.count ? at(index) : .null
    case ("mod", 2):
      guard case .number(let a, let unit) = at(0), case .number(let b, nil) = at(1) else {
        return at(0) == .null || at(1) == .null ? .null : .uncertain
      }
      guard b != 0 else { return .null }
      // Floored: the result has the sign of the divisor.
      return .number(Formulas.significant(a - b * (a / b).rounded(.down)), unit: unit)
    case ("is_missing", 1):
      let value = at(0)
      return value == .uncertain ? .uncertain : .bool(value == .null)
    case ("abs", 1), ("floor", 1), ("ceil", 1), ("round", 1), ("round", 2):
      return rounded(name, at(0), positional.count == 2 ? at(1) : .number(0, unit: nil))
    case ("min", 2...), ("max", 2...): return extreme(name == "min", positional.indices.map(at))
    case ("today", 0): return .date(scope.last(self))
    case ("now", 0): return .instant(scope.end(self))
    case ("clock", 1), ("hour", 1), ("minute", 1): return time(name, at(0))
    case ("days_since", 1): return daysSince(positional[0], scope)
    case ("date", 1): return date(at(0))
    case ("weekday", 1):
      switch date(at(0)) {
      case .date(let day): return .number(Double(day.weekday.rawValue), unit: nil)
      case let other: return other == .null ? .null : .uncertain
      }
    case ("days_between", 2):
      switch (date(at(0)), date(at(1))) {
      case (.date(let from), .date(let to)): return .number(Double(from.days(to: to)), unit: nil)
      case (.uncertain, _), (_, .uncertain): return .uncertain
      default: return .null
      }
    case ("since", 1), ("last_entry", 1), ("last_entry", 2):
      return lastMatching(name, positional, scope)
    case ("ema", 1), ("ema", 2):
      return ema(positional, keyword, scope)
    case ("sd", 1), ("sd", 2):
      return deviation(
        positional, window: positional.count == 2 ? positional[1] : keyword("days"), scope)
    case ("rate", 2): return rate(positional[0], positional[1], scope)
    case ("time_between", 2): return timeBetween(positional[0], positional[1], scope)
    case ("count", 1), ("sum", 1), ("share", 1), ("last", 1), ("median", 1), ("distinct_days", 1):
      return arguments.count == 1 ? reduce(name, positional[0], scope) : .uncertain
    case ("share_of_options", 1):
      return arguments.count == 1 ? shareOfOptions(positional[0], scope) : .uncertain
    case ("count_since", 2), ("sum_since", 2):
      return since(String(name.dropLast("_since".count)), positional[0], at(1), scope)
    case ("eta", 3): return eta(positional, scope)
    case ("datetime", 2): return datetime(date(at(0)), time("clock", at(1)))
    case ("date_of", 3): return dateOf(positional.indices.map(at))
    case ("slot_state", 3), ("slot_time", 3): return slot(name, positional, scope)
    case ("between", 3):
      let (x, low, high) = (at(0), at(1), at(2))
      if [x, low, high].contains(.uncertain) { return .uncertain }
      if [x, low, high].contains(.null) { return .null }
      guard let above = compare(x, low), let below = compare(x, high) else { return .uncertain }
      return .bool(above >= 0 && below <= 0)
    default: return .uncertain
    }
  }

  /// `slot_state(@self, d, i)` or `slot_time(@self, d, i)`: the state or the scheduled instant of
  /// day `d`'s `i`th slot in clock order, from 1; null for a slot the day does not have. Another
  /// tracker's slots are uncertain.
  private func slot(_ name: String, _ arguments: [Expression], _ scope: Scope) -> FormulaValue {
    guard case .tracker("self", nil) = arguments[0] else { return .uncertain }
    let (day, position) = (date(evaluate(arguments[1], scope)), evaluate(arguments[2], scope))
    if day == .uncertain || position == .uncertain { return .uncertain }
    guard case .date(let day) = day, case .number(let index, nil) = position else {
      return day == .null || position == .null ? .null : .uncertain
    }
    guard let slots = slots(on: day, depth: scope.depth + 1) else { return .uncertain }
    guard index == index.rounded(), index >= 1, index <= Double(slots.count) else { return .null }
    let slot = slots[Int(index) - 1]
    return name == "slot_state" ? .text(slot.state.rawValue) : .instant(slot.at.milliseconds)
  }

  /// The date an instant falls on in its zone, or the date a text spells; a date is itself.
  private func date(_ value: FormulaValue) -> FormulaValue {
    switch value {
    case .date, .null, .uncertain: return value
    case .instant(let milliseconds):
      return .date(boundary.zone.wallClock(at: Instant(milliseconds: milliseconds)).day)
    case .text(let text): return Day(text).map(FormulaValue.date) ?? .null
    default: return .uncertain
    }
  }

  private func rounded(_ name: String, _ value: FormulaValue, _ digits: FormulaValue)
    -> FormulaValue
  {
    guard case .number(let x, let unit) = value else { return value == .null ? .null : .uncertain }
    guard let places = digits.number else { return .uncertain }
    let scale = pow(10, places)
    switch name {
    case "abs": return .number(Swift.abs(x), unit: unit)
    case "floor": return .number(x.rounded(.down), unit: unit)
    case "ceil": return .number(x.rounded(.up), unit: unit)
    // Half away from zero (`evaluation.md`, Numbers).
    default: return .number((x * scale).rounded(.toNearestOrAwayFromZero) / scale, unit: unit)
    }
  }

  private func extreme(_ least: Bool, _ values: [FormulaValue]) -> FormulaValue {
    var best: FormulaValue?
    for value in values {
      if value == .uncertain { return .uncertain }
      if value == .null { return .null }
      guard let current = best else {
        best = value
        continue
      }
      guard let order = compare(value, current) else { return .uncertain }
      if least ? order < 0 : order > 0 { best = value }
    }
    return best ?? .null
  }

  /// `clock`, `hour` and `minute` of an instant, in the zone of the tracker's log, or of a clock.
  private func time(_ name: String, _ value: FormulaValue) -> FormulaValue {
    let seconds: Int
    switch value {
    case .instant(let milliseconds):
      seconds = boundary.zone.wallClock(at: Instant(milliseconds: milliseconds)).time.seconds
    case .clock(let clock): seconds = clock
    case .text(let text):
      guard let clock = ClockTime(text) else { return .null }
      seconds = clock.seconds
    case .null: return .null
    default: return .uncertain
    }
    switch name {
    case "hour": return .number(Double(seconds / 3600), unit: nil)
    case "minute": return .number(Double(seconds % 3600 / 60), unit: nil)
    default: return .clock(seconds)
    }
  }

  /// The first day the tracker's history holds: its `created`, or its first entry's day when that
  /// is earlier.
  var origin: Day? {
    [rules.created, history.readings.keys.min()].compactMap { $0 }.min()
  }

  /// `days_since(pred | @self)`: the logical days from the last day at or before the scope's on
  /// which the predicate holds, or which holds an entry.
  private func daysSince(_ argument: Expression, _ scope: Scope) -> FormulaValue {
    let last = scope.last(self)
    guard let origin, origin <= last else { return .null }
    var day = last
    while day >= origin {
      let holds: FormulaValue
      if case .tracker("self", nil) = argument {
        holds = .bool(!(history.readings[day] ?? []).isEmpty)
      } else if case .tracker = argument {
        return .uncertain
      } else {
        holds = evaluate(argument, Scope(level: .day(day), depth: scope.depth))
      }
      switch holds {
      case .bool(true): return .number(Double(day.days(to: last)), unit: nil)
      case .bool(false), .null: break
      default: return .uncertain
      }
      day = day.adding(days: -1)
    }
    return .null
  }

  /// `since(pred)`, `last_entry(@self)` and `last_entry(@self, pred)`: the instant of the last entry
  /// at or before the scope's end that matches, or the duration from it to that end. The last
  /// match without a time has no instant, so the result is uncertain.
  private func lastMatching(_ name: String, _ arguments: [Expression], _ scope: Scope)
    -> FormulaValue
  {
    let predicate: Expression?
    if name == "since" {
      if case .tracker = arguments[0] { return .uncertain }
      predicate = arguments[0]
    } else {
      guard case .tracker("self", nil) = arguments[0] else { return .uncertain }
      predicate = arguments.count == 2 ? arguments[1] : nil
    }
    let end = scope.end(self)
    let last = scope.last(self)
    for day in history.readings.keys.filter({ $0 <= last }).sorted(by: >) {
      let entries = (history.readings[day] ?? []).filter { reading in
        guard let at = reading.instant else { return true }
        return at <= end
      }
      var matched: [Reading] = []
      for entry in entries {
        guard let predicate else {
          matched.append(entry)
          continue
        }
        switch evaluate(predicate, Scope(level: .day(day), depth: scope.depth, entry: entry)) {
        case .bool(true): matched.append(entry)
        case .bool(false), .null: break
        default: return .uncertain
        }
      }
      guard !matched.isEmpty else { continue }
      guard let instant = matched.compactMap(\.instant).max(),
        matched.allSatisfy({ $0.instant != nil })
      else { return .uncertain }
      if name == "since" { return .number(Double(end - instant) / 1000, unit: "s") }
      return .instant(instant)
    }
    return .null
  }

  /// `ema(x, n | alpha: | half_life: | tau:, fill:)` over the day series of a path or a day
  /// metric, from its first observation through the scope's day. Under `fill: 'skip'`, the
  /// default, a day without its own value is null, so a trend breaks at the gap.
  private func ema(
    _ positional: [Expression], _ keyword: (String) -> Expression?, _ scope: Scope
  ) -> FormulaValue {
    guard case .name(let name) = positional[0] else { return .uncertain }
    let constant = { (expression: Expression?) -> Double? in
      expression.flatMap { evaluate($0, scope).number }
    }
    let alpha: Double
    if positional.count == 2, let n = constant(positional[1]), n > 0 {
      alpha = 2 / (n + 1)
    } else if let a = constant(keyword("alpha")) {
      alpha = a
    } else if let h = constant(keyword("half_life")), h > 0 {
      alpha = 1 - pow(2, -1 / h)
    } else if let t = constant(keyword("tau")), t > 0 {
      alpha = 1 / t
    } else {
      return .uncertain
    }
    guard alpha > 0, alpha <= 1 else { return .uncertain }
    var fill = "skip"
    if let written = keyword("fill") {
      guard case .text(let text) = written, ["hold", "zero", "skip"].contains(text) else {
        return .uncertain
      }
      fill = text
    }
    let last = scope.last(self)
    guard let origin, origin <= last else { return .null }
    var state: Double?
    var observed: Double?
    var unit: String?
    var today: FormulaValue = .null
    for offset in 0...origin.days(to: last) {
      let day = origin.adding(days: offset)
      var observation: Double?
      switch evaluate(.name(name), Scope(level: .day(day), depth: scope.depth)) {
      case .number(let value, let written):
        observation = value
        observed = value
        unit = written
      case .null:
        if state != nil, fill == "hold" { observation = observed }
        if state != nil, fill == "zero" { observation = 0 }
      default: return .uncertain
      }
      if let observation { state = state.map { $0 + alpha * (observation - $0) } ?? observation }
      today = observation == nil ? .null : state.map { .number($0, unit: unit) } ?? .null
    }
    return today
  }

  /// The days a series function reads: the last `window` days through the scope's last day, or
  /// without one the scope's own days, a bucket's or a day; nil when the window is not a whole
  /// number of at least one day.
  private func days(_ window: Expression?, _ scope: Scope) -> [Day]? {
    let last = scope.last(self)
    let count: Int
    if let window {
      guard case .number(let n, nil) = evaluate(window, scope), n >= 1, n == n.rounded() else {
        return nil
      }
      count = Int(n)
    } else if case .period(let span) = scope.level {
      count = span.first.days(to: last) + 1
    } else if case .nowIn(let span) = scope.level {
      count = span.first.days(to: last) + 1
    } else if scope.day != nil {
      count = 1
    } else {
      guard let origin, origin <= last else { return [] }
      count = origin.days(to: last) + 1
    }
    return count < 1 ? [] : (0..<count).map { last.adding(days: $0 - count + 1) }
  }

  /// The values of a name over `days`: a metric's once a day, any other path's once an entry;
  /// nil when one is uncertain or is not a number in the first one's unit.
  private func values(of argument: Expression, on days: [Day], _ scope: Scope)
    -> (numbers: [Double], unit: String?)?
  {
    guard case .name(let name) = argument else { return nil }
    let daily = rules.metrics.contains { $0.name == name }
    var numbers: [Double] = []
    var unit: String??
    for day in days {
      let entries = daily ? [nil] : (history.readings[day] ?? []).map(Optional.some)
      for entry in entries {
        let read = evaluate(argument, Scope(level: .day(day), depth: scope.depth, entry: entry))
        switch read {
        case .number(let value, let written):
          guard let first = unit else {
            unit = .some(written)
            numbers.append(value)
            continue
          }
          guard let converted = convert(value, from: written, to: first) else { return nil }
          numbers.append(converted)
        case .null: continue
        default: return nil
        }
      }
    }
    return (numbers, unit ?? nil)
  }

  /// `sd(x)`, `sd(x, n)` and `sd(x, days: n)`: the sample standard deviation of the values of `x`
  /// over the scope's days or the window; null with fewer than two.
  private func deviation(_ positional: [Expression], window: Expression?, _ scope: Scope)
    -> FormulaValue
  {
    guard let days = days(window, scope), let read = values(of: positional[0], on: days, scope)
    else { return .uncertain }
    let numbers = read.numbers
    guard numbers.count >= 2 else { return .null }
    let mean = numbers.reduce(0, +) / Double(numbers.count)
    let squares = numbers.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
    return .number(
      Self.significant((squares / Double(numbers.count - 1)).squareRoot()), unit: read.unit)
  }

  /// `rate(x, n)`: the least-squares slope of the day values of `x` over the last `n` days, per
  /// day and in the unit of `x`; null with fewer than two days holding a value.
  private func rate(_ argument: Expression, _ window: Expression, _ scope: Scope) -> FormulaValue {
    guard let days = days(window, scope), case .name = argument else { return .uncertain }
    var points: [(x: Double, y: Double)] = []
    var unit: String??
    for (offset, day) in days.enumerated() {
      switch evaluate(argument, Scope(level: .day(day), depth: scope.depth)) {
      case .number(let value, let written):
        let first: String? = unit ?? written
        unit = .some(first)
        guard let converted = convert(value, from: written, to: first) else { return .uncertain }
        points.append((Double(offset), converted))
      case .null: continue
      default: return .uncertain
      }
    }
    guard points.count >= 2 else { return .null }
    let meanX = points.reduce(0) { $0 + $1.x } / Double(points.count)
    let meanY = points.reduce(0) { $0 + $1.y } / Double(points.count)
    let spread = points.reduce(0) { $0 + ($1.x - meanX) * ($1.x - meanX) }
    let slope = points.reduce(0) { $0 + ($1.x - meanX) * ($1.y - meanY) } / spread
    return .number(Self.significant(slope), unit: unit ?? nil)
  }

  /// `time_between(x, n)`: the median of the days between each of the last `n` days on which `x`
  /// holds, through the scope's last day, as a duration; null with fewer than two such days.
  private func timeBetween(_ argument: Expression, _ count: Expression, _ scope: Scope)
    -> FormulaValue
  {
    guard case .number(let n, nil) = evaluate(count, scope), n >= 1, n == n.rounded() else {
      return .uncertain
    }
    let last = scope.last(self)
    guard let origin, origin <= last else { return .null }
    var matched: [Day] = []
    var day = last
    while day >= origin, matched.count < Int(n) {
      switch evaluate(argument, Scope(level: .day(day), depth: scope.depth)) {
      case .bool(true): matched.append(day)
      case .bool(false), .null: break
      default: return .uncertain
      }
      day = day.adding(days: -1)
    }
    guard matched.count >= 2 else { return .null }
    let gaps = zip(matched.dropFirst(), matched).map { Double($0.days(to: $1)) }.sorted()
    let middle = gaps.count / 2
    let median = gaps.count % 2 == 1 ? gaps[middle] : (gaps[middle - 1] + gaps[middle]) / 2
    return .number(median * 86_400, unit: "s")
  }

  /// `datetime(d, clock)`: the instant the clock reads on logical day `d` in the log's zone, a
  /// clock before the rollover on the next calendar date, as a time field's is.
  private func datetime(_ day: FormulaValue, _ clock: FormulaValue) -> FormulaValue {
    guard case .date(let day) = day, case .clock(let seconds) = clock,
      let time = ClockTime(hour: seconds / 3600, minute: seconds % 3600 / 60, second: seconds % 60)
    else { return day == .null || clock == .null ? .null : .uncertain }
    return .instant(boundary.resolve(time, offsetSeconds: nil, under: day).settled.milliseconds)
  }

  /// `date_of(y, m, d)`: months carry into years, a day past the month's end is its last day, and
  /// a day below 1 is null.
  private func dateOf(_ values: [FormulaValue]) -> FormulaValue {
    if values.contains(.uncertain) { return .uncertain }
    if values.contains(.null) { return .null }
    let whole = values.compactMap { value -> Int? in
      guard case .number(let number, nil) = value, number == number.rounded(),
        Swift.abs(number) < 1_000_000
      else { return nil }
      return Int(number)
    }
    guard whole.count == 3 else { return .uncertain }
    guard whole[2] >= 1 else { return .null }
    return .date(Day.clamped(year: whole[0], month: whole[1], day: whole[2]))
  }

  /// `eta(x, target, n)`: the day `x` reaches `target` moving from its as-of value on the scope's
  /// last day at its change over the last `n` days, `n` a day; rounded up to a whole day, that day
  /// itself once reached, and null when the rate is zero or points away, or the window starts
  /// before the first value.
  private func eta(_ positional: [Expression], _ scope: Scope) -> FormulaValue {
    guard case .name = positional[0],
      case .number(let n, nil) = evaluate(positional[2], scope), n >= 1, n == n.rounded()
    else { return .uncertain }
    let last = scope.last(self)
    guard case .some(let current) = asOf(positional[0], last, scope) else { return .uncertain }
    guard let current else { return .null }
    let goal = evaluate(positional[1], scope)
    guard case .number(let written, let unit) = goal,
      let target = convert(written, from: unit, to: current.unit)
    else { return goal == .null ? .null : .uncertain }
    if Self.significant(current.value) == Self.significant(target) { return .date(last) }
    guard case .some(let before) = asOf(positional[0], last.adding(days: -Int(n)), scope) else {
      return .uncertain
    }
    guard let before, let value = convert(before.value, from: before.unit, to: current.unit) else {
      return .null
    }
    let rate = (current.value - value) / n
    guard rate != 0 else { return .null }
    let days = Self.significant((target - current.value) / rate)
    // A date past the last one a file can write is no date to show.
    guard days >= 0, let end = Day(year: 9999, month: 12, day: 31),
      days.rounded(.up) <= Double(last.days(to: end))
    else { return .null }
    return .date(last.adding(days: Int(days.rounded(.up))))
  }

  /// The as-of value of a name on a day: its value on the latest day at or before it that has one,
  /// from the tracker's first day; nil inside when there is none, and nil outside when a value is
  /// uncertain or not a number.
  private func asOf(_ argument: Expression, _ day: Day, _ scope: Scope)
    -> (value: Double, unit: String?)??
  {
    guard let origin else { return .some(nil) }
    var day = day
    while day >= origin {
      switch evaluate(argument, Scope(level: .day(day), depth: scope.depth)) {
      case .number(let value, let unit): return .some((value, unit))
      case .null: day = day.adding(days: -1)
      default: return nil
      }
    }
    return .some(nil)
  }
}
