import UnicordFormat

import func Foundation.log10
import func Foundation.pow

/// A value a formula computes (`spec/engine/evaluation.md`). A duration is a number in `s`.
public enum FormulaValue: Sendable, Equatable {
  case number(Double, unit: String?)
  case bool(Bool)
  case text(String)
  case date(Day)
  /// An instant, in milliseconds since 1970.
  case instant(Int)
  /// A time of day, in seconds since midnight.
  case clock(Int)
  /// Values in order, as the options a `multiple` choice holds (`spec/engine/checklists.md`).
  case list([FormulaValue])
  case null
  /// What this evaluator does not compute: never guessed, never zero.
  case uncertain

  var number: Double? {
    if case .number(let value, _) = self { return value }
    return nil
  }
}

/// The formulas of one tracker evaluated over its history, at a day or as of now
/// (`spec/engine/evaluation.md`). The functions it computes are those `evaluation.md`, Functions
/// computed here, lists; any other call, and a path at a level it does not read, is uncertain.
public struct Formulas: Sendable {
  public enum Level: Sendable, Equatable {
    case day(Day)
    /// A bucket: a period metric's, whose windows end on its last day that has begun.
    case period(DaySpan)
    case now
    /// The current bucket of a `now` metric's declared period, as of now.
    case nowIn(DaySpan)
  }

  public let history: History
  public let boundary: DayBoundary
  public let now: Instant

  public init(history: History, boundary: DayBoundary, now: Instant) {
    // A goal on a metric evaluates it with the same day boundary and instant.
    var history = history
    history.boundary = history.boundary ?? boundary
    history.now = history.now ?? now
    self.history = history
    self.boundary = boundary
    self.now = now
  }

  var rules: TrackerRules { history.rules }

  /// A metric's value at its own level: a day metric on `day`, today by default; a `now` metric
  /// as of now; a period metric over the one day.
  public func metric(_ name: String, on day: Day? = nil) -> FormulaValue {
    metric(name, on: day, depth: 0)
  }

  /// A period metric over the bucket `span`; a day metric on the span's last day that has begun,
  /// and a `now` metric as of now.
  public func metric(_ name: String, over span: DaySpan) -> FormulaValue {
    guard let metric = rules.metrics.first(where: { $0.name == name }) else { return .uncertain }
    guard metric.level == .period else {
      return self.metric(name, on: Swift.min(span.last, history.today))
    }
    guard let expression = metric.expression else { return .uncertain }
    return evaluate(expression, Scope(level: .period(span), depth: 1))
  }

  /// A day metric's values from `first` through `last`, a day without one null, so a line drawn
  /// from them breaks at the gap instead of joining across it.
  public func series(_ name: String, from first: Day, through last: Day) -> [(Day, FormulaValue)] {
    guard first <= last else { return [] }
    return (0...first.days(to: last)).map { offset in
      let day = first.adding(days: offset)
      return (day, metric(name, on: day))
    }
  }

  /// `expression` evaluated at `level`.
  public func evaluate(_ expression: Expression, at level: Level) -> FormulaValue {
    evaluate(expression, Scope(level: level, depth: 0))
  }

  private func metric(_ name: String, on day: Day?, depth: Int) -> FormulaValue {
    // A metric reading itself, directly or through others, is a cycle the parser refuses.
    guard depth < 16, let metric = rules.metrics.first(where: { $0.name == name }),
      let expression = metric.expression
    else { return .uncertain }
    switch metric.level {
    case .day:
      return evaluate(expression, Scope(level: .day(day ?? history.today), depth: depth + 1))
    case .now:
      let span = metric.period.flatMap {
        history.calendar(nil).span(of: $0, containing: history.today)
      }
      return evaluate(expression, Scope(level: span.map(Level.nowIn) ?? .now, depth: depth + 1))
    case .period:
      let day = day ?? history.today
      return evaluate(
        expression, Scope(level: .period(DaySpan(ordered: day, day)), depth: depth + 1))
    }
  }

  /// Where an expression is evaluated: a day or now, or one entry for a predicate over entries.
  struct Scope {
    var level: Level
    var depth: Int
    var entry: Reading?
    /// Names bound to values, as a schedule's `due` binds `d` to the day it judges.
    var bound: [String: FormulaValue] = [:]

    /// The last instant the scope sees: now, or the end of its last day when that is earlier.
    func end(_ formulas: Formulas) -> Int {
      switch level {
      case .now, .nowIn: return formulas.now.milliseconds
      default: break
      }
      let day = last(formulas)
      return min(formulas.boundary.window(of: day).end.milliseconds - 1, formulas.now.milliseconds)
    }

    var day: Day? {
      if case .day(let day) = level { return day }
      return nil
    }

    /// The last day the scope reads: its day, its bucket's last day that has begun, or today.
    func last(_ formulas: Formulas) -> Day {
      switch level {
      case .day(let day): day
      case .period(let span): min(span.last, formulas.history.today)
      case .now, .nowIn: formulas.history.today
      }
    }
  }

  func evaluate(_ expression: Expression, _ scope: Scope) -> FormulaValue {
    switch expression {
    case .number(let text):
      return Reading.decimal(text).map { .number($0, unit: nil) } ?? .uncertain
    case .quantity(let text, let unit):
      return Reading.decimal(text).map { .number($0, unit: unit) } ?? .uncertain
    case .text(let text): return .text(text)
    case .bool(let value): return .bool(value)
    case .null: return .null
    case .name(let name): return value(of: name, scope)
    case .negate(let operand):
      if case .number(let value, let unit) = evaluate(operand, scope) {
        return .number(-value, unit: unit)
      }
      return evaluate(operand, scope) == .null ? .null : .uncertain
    case .not(let operand):
      switch evaluate(operand, scope) {
      case .bool(let value): return .bool(!value)
      case .null: return .null
      default: return .uncertain
      }
    case .binary(let op, let left, let right): return binary(op, left, right, scope)
    case .call(let name, let arguments): return call(name, arguments, scope)
    case .path(let base, let key): return path(base, key, scope)
    case .tracker, .list, .map, .filter: return .uncertain
    }
  }

  /// A bare name: a path's value for the entry or the day, or another metric.
  private func value(of name: String, _ scope: Scope) -> FormulaValue {
    if let value = scope.bound[name] { return value }
    if let entry = scope.entry {
      // A computed field reads the entry's own values; a formula never reads itself.
      if let field = rules.computed.first(where: { $0.name == name }) {
        guard scope.depth < 16, let expression = field.expression else { return .uncertain }
        var inner = scope
        inner.depth += 1
        return evaluate(expression, inner)
      }
      if let options = union(name, scope) { return options }
      return Self.value(of: name, entry, rules)
    }
    if rules.metrics.contains(where: { $0.name == name }) {
      return metric(name, on: scope.day ?? scope.last(self), depth: scope.depth)
    }
    if let options = union(name, scope) { return options }
    if case .period(let span) = scope.level {
      let bucket = bucket(Selection(path: name == "value" ? nil : name), span)
      return bucket.uncertain ? .uncertain : Self.typed(bucket.value, rules.judged(by: name))
    }
    guard let day = scope.day else { return .uncertain }
    let judged = rules.judged(by: name)
    let readings = (history.readings[day] ?? []).map { $0.reading(by: judged) }
    let reduced = TodayNumbers.reduce(readings, rules: judged, closed: day < history.today)
    if reduced.uncertain { return .uncertain }
    return Self.typed(reduced.number, judged)
  }

  /// `it.date`, or `entry.<key>` and `self.<key>` on the entry in scope: the instant it starts or
  /// ends, its duration, or a value it holds. Any other path is uncertain.
  private func path(_ base: Expression, _ key: String, _ scope: Scope) -> FormulaValue {
    // `it.date` is the day of the element in scope: a day, or the day an entry is filed under.
    if case .name("it") = base, key == "date", let day = scope.entry?.day ?? scope.day {
      return .date(day)
    }
    guard let entry = scope.entry, case .name(let name) = base, name == "entry" || name == "self"
    else { return .uncertain }
    switch key {
    case "start":
      return (entry.span?.lowerBound ?? entry.instant).map(FormulaValue.instant) ?? .null
    case "end": return entry.span.map { .instant($0.upperBound) } ?? .null
    case "dur": return entry.span.map { .number(Double($0.count) / 1000, unit: "s") } ?? .null
    default: return value(of: key, scope)
    }
  }

  /// A path's value on one entry.
  static func value(of name: String, _ entry: Reading, _ rules: TrackerRules) -> FormulaValue {
    let judged = rules.judged(by: name)
    let reading = entry.reading(by: judged)
    if reading.foreignUnit || reading.unknown { return .uncertain }
    return typed(reading.number, judged)
  }

  /// A reduced number as the value its kind is: a check's as true or false, a duration in `s`.
  static func typed(_ number: Double?, _ rules: TrackerRules) -> FormulaValue {
    guard let number else { return .null }
    switch rules.kind {
    case .check: return .bool(number > 0)
    case .duration: return .number(number, unit: "s")
    default: return .number(number, unit: rules.unit)
    }
  }

  private func binary(
    _ op: Expression.Operator, _ left: Expression, _ right: Expression, _ scope: Scope
  ) -> FormulaValue {
    let a = evaluate(left, scope)
    switch op {
    case .and, .or:
      // Three-valued logic: false and anything is false, true or anything is true.
      let b = evaluate(right, scope)
      let decisive = op == .or
      if a == .bool(decisive) || b == .bool(decisive) { return .bool(decisive) }
      if a == .uncertain || b == .uncertain { return .uncertain }
      if a == .null || b == .null { return .null }
      guard case .bool = a, case .bool = b else { return .uncertain }
      return .bool(!decisive)
    default: break
    }
    let b = evaluate(right, scope)
    if a == .uncertain || b == .uncertain { return .uncertain }
    switch op {
    case .equal, .notEqual:
      if a == .null || b == .null {
        return .bool((a == .null) == (b == .null) ? op == .equal : op != .equal)
      }
      let same = compare(a, b).map { $0 == 0 } ?? (a == b)
      return .bool(op == .equal ? same : !same)
    case .less, .lessOrEqual, .greater, .greaterOrEqual:
      if a == .null || b == .null { return .null }
      guard let order = compare(a, b) else { return .uncertain }
      switch op {
      case .less: return .bool(order < 0)
      case .lessOrEqual: return .bool(order <= 0)
      case .greater: return .bool(order > 0)
      default: return .bool(order >= 0)
      }
    case .plus, .minus, .times, .divided, .power:
      if a == .null || b == .null { return .null }
      if case .number(let value, let unit) = arithmetic(op, a, b) {
        return .number(Self.significant(value), unit: unit)
      }
      return arithmetic(op, a, b)
    case .and, .or, .isIn, .contains: return .uncertain
    }
  }

  private func arithmetic(_ op: Expression.Operator, _ a: FormulaValue, _ b: FormulaValue)
    -> FormulaValue
  {
    guard case .number(let x, let xu) = a, case .number(let y, let yu) = b else {
      return .uncertain
    }
    switch op {
    case .plus, .minus:
      guard let y = convert(y, from: yu, to: xu) else { return .uncertain }
      return .number(op == .plus ? x + y : x - y, unit: xu)
    case .times:
      // Unit algebra beyond a plain factor is not computed here.
      guard xu == nil || yu == nil else { return .uncertain }
      return .number(x * y, unit: xu ?? yu)
    case .divided:
      guard y != 0 else { return .null }
      if yu == nil { return .number(x / y, unit: xu) }
      guard let y = convert(y, from: yu, to: xu) else { return .uncertain }
      return .number(x / y, unit: nil)
    default:
      guard xu == nil, yu == nil else { return .uncertain }
      let result = pow(x, y)
      return result.isFinite ? .number(result, unit: nil) : .null
    }
  }

  /// `value` rounded to 15 significant digits, as every observable value is
  /// (`evaluation.md`, Numbers): `0.1 + 0.2` is 0.3.
  static func significant(_ value: Double) -> Double {
    guard value.isFinite, value != 0 else { return value }
    let scale = pow(10, 14 - log10(Swift.abs(value)).rounded(.down))
    let result = (value * scale).rounded(.toNearestOrAwayFromZero) / scale
    return result.isFinite ? result : value
  }

  /// `value` from one unit to another; a plain number stands for any unit.
  func convert(_ value: Double, from: String?, to: String?) -> Double? {
    guard let from, let to, from != to else { return value }
    return rules.units.convert(value, from: from, to: to)
  }

  /// The order of two values of one kind: negative, zero or positive; nil when they do not
  /// compare.
  func compare(_ a: FormulaValue, _ b: FormulaValue) -> Int? {
    func order<T: Comparable>(_ x: T, _ y: T) -> Int { x < y ? -1 : x > y ? 1 : 0 }
    switch (a, b) {
    case (.number(let x, let xu), .number(let y, let yu)):
      return convert(y, from: yu, to: xu).map { order(Self.significant(x), Self.significant($0)) }
    case (.date(let x), .date(let y)): return order(x, y)
    case (.instant(let x), .instant(let y)): return order(x, y)
    case (.clock(let x), .clock(let y)): return order(x, y)
    case (.text(let x), .text(let y)): return order(x, y)
    case (.bool(let x), .bool(let y)): return x == y ? 0 : nil
    default: return nil
    }
  }
}
