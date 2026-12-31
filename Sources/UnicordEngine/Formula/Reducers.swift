import UnicordFormat

extension Formulas {
  /// `count`, `sum`, `share`, `last`, `median` and `distinct_days` over the elements a scope sees
  /// (`spec/engine/evaluation.md`, Scopes): the reducer of nothing is 0 for `count` and
  /// `distinct_days`, and null for the rest, or 0 for `sum`, `last` and `median` where `day.empty`
  /// fills a closed day of the scope.
  func reduce(_ name: String, _ argument: Expression, _ scope: Scope, since: Int? = nil)
    -> FormulaValue
  {
    guard let elements = elements(of: argument, scope, since: since) else { return .uncertain }
    if elements.contains(where: { $0.value == .uncertain }) { return .uncertain }
    let values = elements.map(\.value)
    switch name {
    case "count": return .number(Double(values.count(where: Self.counts)), unit: nil)
    case "distinct_days":
      return .number(
        Double(Set(elements.filter { Self.counts($0.value) }.map(\.day)).count), unit: nil)
    case "share":
      var holds = 0
      var judged = 0
      for value in values where value != .null {
        guard case .bool(let truth) = value else { return .uncertain }
        judged += 1
        if truth { holds += 1 }
      }
      return judged == 0
        ? .null : .number(Self.significant(Double(holds) / Double(judged)), unit: nil)
    case "last":
      return values.last { $0 != .null } ?? empty(argument, scope, since: since)
    default:
      guard let read = numbers(values) else { return .uncertain }
      guard !read.numbers.isEmpty else { return empty(argument, scope, since: since) }
      if name == "sum" {
        return .number(Self.significant(Self.total(read.numbers)), unit: read.unit)
      }
      let sorted = read.numbers.sorted()
      let rank = Double(sorted.count - 1) / 2
      let low = sorted[Int(rank.rounded(.down))]
      let high = sorted[Int(rank.rounded(.up))]
      return .number(
        Self.significant(low + (high - low) * (rank - rank.rounded(.down))), unit: read.unit)
    }
  }

  /// `count_since(x, since)` and `sum_since(x, since)`: the reducer over the elements from a date's
  /// first instant, or an instant, through the scope's end.
  func since(_ name: String, _ argument: Expression, _ bound: FormulaValue, _ scope: Scope)
    -> FormulaValue
  {
    switch bound {
    case .date(let day):
      return reduce(name, argument, scope, since: boundary.window(of: day).start.milliseconds)
    case .instant(let milliseconds): return reduce(name, argument, scope, since: milliseconds)
    case .null: return .null
    default: return .uncertain
    }
  }

  /// One value a reducer reads, with the logical day it belongs to.
  struct Element {
    var day: Day
    var value: FormulaValue
  }

  /// The elements a reducer reads: one per entry the scope sees, the argument read on it, or one
  /// per day for an argument that reads a day metric; nil for an argument this reader does not
  /// reduce. A now scope, and a `since` bound, see entries only up to the scope's end; a bucket
  /// sees every entry of its days, future-dated ones included.
  private func elements(of argument: Expression, _ scope: Scope, since: Int?) -> [Element]? {
    guard scope.entry == nil else { return nil }
    var read = argument
    var each = false
    if case .call("each", let inner) = argument, Self.entries(inner) {
      each = true
    } else if case .path(.call("each", let inner), let key) = argument, Self.entries(inner) {
      read = .name(key)
    }
    guard let metric = each ? false : reads(read) else { return nil }
    let (first, last, end) = bounds(scope, since: since)
    guard let origin, first <= last else { return [] }
    if metric {
      // A day metric is read once a day, through today at the latest.
      let from = Swift.max(first, origin)
      let to = Swift.min(last, history.today)
      guard from <= to else { return [] }
      return (0...from.days(to: to)).map { offset in
        let day = from.adding(days: offset)
        return Element(day: day, value: evaluate(read, Scope(level: .day(day), depth: scope.depth)))
      }
    }
    var elements: [Element] = []
    for day in history.readings.keys.filter({ $0 >= first && $0 <= last }).sorted() {
      for entry in history.readings[day] ?? [] {
        let at = entry.instant ?? boundary.window(of: day).start.milliseconds
        if let end, at > end { continue }
        if let since, at < since { continue }
        let value =
          each
          ? .bool(true)
          : evaluate(read, Scope(level: .day(day), depth: scope.depth, entry: entry))
        elements.append(Element(day: day, value: value))
      }
    }
    return elements
  }

  /// The days a scope's reducers read, and the last instant they see: nil for a bucket or a day,
  /// which see every entry of their days.
  func bounds(_ scope: Scope, since: Int?) -> (first: Day, last: Day, end: Int?) {
    if let since {
      let first = boundary.day(containing: Instant(milliseconds: since))
      return (first, scope.last(self), scope.end(self))
    }
    switch scope.level {
    case .day(let day): return (day, day, nil)
    case .period(let span): return (span.first, span.last, nil)
    case .now: return (origin ?? history.today, history.today, now.milliseconds)
    case .nowIn(let span): return (span.first, history.today, now.milliseconds)
    }
  }

  /// Whether `each(...)` names the entries.
  private static func entries(_ arguments: [Expression.Argument]) -> Bool {
    arguments.count == 1 && arguments[0].label == nil && arguments[0].value == .name("entries")
  }

  /// Whether an argument reads a day metric (true), only the entry's values (false), or something
  /// a reducer does not read per element (nil): another tracker, a collection or a nested reducer.
  private func reads(_ expression: Expression) -> Bool? {
    switch expression {
    case .number, .quantity, .text, .bool, .null: return false
    case .name(let name): return rules.metrics.contains { $0.name == name }
    case .negate(let operand), .not(let operand): return reads(operand)
    case .binary(_, let left, let right):
      guard let a = reads(left), let b = reads(right) else { return nil }
      return a || b
    case .call(let name, let arguments):
      guard !Self.reducers.contains(name), name != "each" else { return nil }
      var metric = false
      for argument in arguments {
        guard let read = reads(argument.value) else { return nil }
        metric = metric || read
      }
      return metric
    case .path(.name(let base), _) where ["entry", "self", "it"].contains(base): return false
    case .path, .tracker, .list, .map, .filter: return nil
    }
  }

  /// The reducers this reader computes over a scope.
  static let reducers: Set<String> = [
    "count", "sum", "share", "last", "median", "distinct_days", "count_since", "sum_since",
    "share_of_options",
  ]

  /// An element counts when it holds a value: true for a predicate, anything but null otherwise.
  private static func counts(_ value: FormulaValue) -> Bool {
    value != .null && value != .bool(false)
  }

  /// The numbers among values, each in the first one's unit; nil when one is not a number or
  /// does not convert.
  private func numbers(_ values: [FormulaValue]) -> (numbers: [Double], unit: String?)? {
    var numbers: [Double] = []
    var unit: String??
    for value in values where value != .null {
      guard case .number(let number, let written) = value else { return nil }
      let first: String? = unit ?? written
      unit = .some(first)
      guard let converted = convert(number, from: written, to: first) else { return nil }
      numbers.append(converted)
    }
    return (numbers, unit ?? nil)
  }

  /// A reducer of nothing: 0 where `day.empty` fills a closed day of the scope, else null.
  func empty(_ argument: Expression, _ scope: Scope, since: Int?) -> FormulaValue {
    let (first, last, _) = bounds(scope, since: since)
    guard rules.emptyZero, let origin,
      Swift.max(first, origin) < Swift.min(last.adding(days: 1), history.today)
    else { return .null }
    if case .name(let name) = argument { return Self.typed(0, rules.judged(by: name)) }
    return .number(0, unit: nil)
  }

  /// A compensated sum, so a long run of decimals adds up to what they spell.
  private static func total(_ numbers: [Double]) -> Double {
    var sum = 0.0
    var carry = 0.0
    for number in numbers {
      let next = sum + number
      carry += Swift.abs(sum) >= Swift.abs(number) ? (sum - next) + number : (number - next) + sum
      sum = next
    }
    return sum + carry
  }
}
