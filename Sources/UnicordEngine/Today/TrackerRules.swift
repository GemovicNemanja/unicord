import UnicordFormat

/// What the day's numbers need from a tracker definition: the primary's kind and unit, its
/// reducer, partitions, empty days, the goals and the streak (`spec/format/tracker.md`, Roles;
/// `judgement.md`). A key this reader does not compute makes the number it feeds uncertain rather
/// than guessed.
public struct TrackerRules: Sendable, Equatable {
  /// The kind of the headline value.
  public enum Kind: String, Sendable, Equatable {
    case check, count, quantity, duration, scale, position
    /// No value: each entry is one occurrence, counted.
    case occurrence
    /// A kind or path whose value this reader does not compute, such as a computed field or a
    /// choice: its number is uncertain, never a count of entries.
    case other
  }

  public var kind: Kind
  public var unit: String?
  /// The path that holds the headline: nil for the positional value, `dur` for the duration, else
  /// a field or a map key (`apps.mail`).
  public var path: String?
  public var session: Bool
  /// The reducer of a day's values, nil when the file names one this reader does not compute.
  public var reducer: Reducer?
  /// A pipeline's period level (`spec/format/rows.md`, Aggregation): how a period of several days
  /// combines the days' values, each reduced by `reducer`. Nil for the reducer's own roll-up.
  public var periodReducer: Reducer?
  /// A pipeline's `weight: entry`: a mean over several days weighs each day by its values.
  public var weighsEntries = false
  public var limit: Bool
  /// The primary is a stock: its period value is its last observation.
  public var stock: Bool
  /// A closed day without a value is zero rather than missing (`day.empty`).
  public var emptyZero: Bool
  /// The path whose values split the tracker into partitions.
  public var partition: String?
  /// Partitions of a stock combine by the sum of each one's latest value (`combine`).
  public var sumOfLasts: Bool
  /// The link field a bare `[[slug]]` binds to.
  public var positionalLink: String?
  /// Each field's default, in its written form, by name.
  public var defaults: [String: String]
  public var created: Day?
  public var goals: [Goal]
  public var streak: Streak?
  public var rollover: ClockTime?
  public var weekStart: Weekday?
  public var yearStart: MonthDay?
  public var presets: [String]
  /// The units its values and targets convert through: the file's own, then `registry.md`'s,
  /// then the built-in ones (`spec/format/units.md`, Scopes).
  public var units: Units
  /// When units are due, nil for a tracker with no schedule, which is due every day.
  public var schedule: Schedule?
  /// The metrics the tracker declares, in the order it writes them.
  public var metrics: [Metric] = []
  /// The entry's computed fields, each read as a formula over the entry's own values.
  public var computed: [Metric] = []
  /// The definition the rules were read from, so a goal can read another path of it.
  let definition: Value

  /// The rules of a tracker definition; `registry` is `registry.md`'s frontmatter, whose units
  /// the definition sees after its own.
  public init(_ tracker: Value, registry: Value? = nil) {
    self.init(
      tracker, primary: tracker["primary"]?.string,
      units: Units(tracker: tracker["units"], registry: registry?["units"]))
  }

  /// The rules of `tracker` with `written` as its headline path.
  init(_ tracker: Value, primary written: String?, units: Units) {
    definition = tracker
    self.units = units
    session = tracker["timing"]?.string == "session"
    limit = tracker["polarity"]?.string == "limit"
    rollover = tracker.at(["day", "rollover"])?.string.flatMap { ClockTime($0) }
    weekStart = tracker["week_start"]?.string.flatMap { Weekday(word: $0) }
    yearStart = tracker["year_start"]?.string.flatMap { MonthDay($0) }
    created = tracker["created"]?.string.flatMap { Day($0) }
    let fields = tracker["fields"]?.members ?? []
    let links = fields.filter { $0.value["kind"]?.string == "link" }
    let positional = links.first { $0.value["positional"]?.bool == true }
    positionalLink = (positional ?? (links.count == 1 ? links[0] : nil))?.key
    var defaults: [String: String] = [:]
    for field in fields {
      guard let value = field.value["default"] else { continue }
      defaults[field.key] =
        value.bool.map { $0 ? "true" : "false" } ?? value.number.map(Self.text) ?? value.string
    }
    self.defaults = defaults

    var spec: Value?
    var unit: String?
    var kind: Kind?
    if let written, written != "value" {
      path = written
      if written == "dur" {
        kind = .duration
      } else if let field = tracker.at(["fields", written]) {
        spec = field
      } else if let dot = written.firstIndex(of: "."),
        let map = tracker.at(["fields", String(written[..<dot])]),
        map["kind"]?.string == "map"
      {
        // A map primary names one key; its values take the map's value spec.
        let key = String(written[written.index(after: dot)...])
        spec = map["value"]
        unit = map.at(["units", key])?.string
        if unit == nil, map["unit_suffix"]?.bool == true, let last = key.lastIndex(of: "_") {
          unit = String(key[key.index(after: last)...])
        }
      } else {
        // A computed field, a metric or a path this reader does not resolve. Its unit is still
        // known when it names a key of maps whose keys carry their unit (`unit_suffix`).
        kind = .other
        if let last = written.split(separator: ".").last, last != Substring(written),
          let underscore = last.lastIndex(of: "_"), Self.suffixesUnits(tracker)
        {
          unit = String(last[last.index(after: underscore)...])
        }
      }
    } else if let value = tracker["value"] {
      path = nil
      spec = value
    } else if written == nil,
      let first = fields.first(where: {
        ["quantity", "count", "duration", "scale"].contains($0.value["kind"]?.string ?? "")
      })
    {
      // The roles' default without a value: the first entry field of a numeric kind.
      path = first.key
      spec = first.value
    } else {
      path = nil
      kind = written == nil ? .occurrence : .other
    }
    if let kind {
      self.kind = kind
    } else {
      let name = spec?["kind"]?.string ?? ""
      let read = name == "boolean" ? .check : Kind(rawValue: name) ?? .other
      self.kind = read == .occurrence ? .other : read
    }
    self.unit = unit ?? spec?["unit"]?.string
    presets = spec?["presets"]?.items?.compactMap { $0.string ?? $0.number.map(Self.text) } ?? []

    let declaredStock = tracker["stock_flow"]?.string
    let fallback = Self.defaultReducer(
      self.kind, stock: declaredStock == "stock", affine: Self.affine(self.unit))
    // The map form names a reducer or a pipeline by path; a path it does not name takes its
    // field's own `aggregate`, then a reducer written alone, then its default.
    let aggregate = tracker["aggregate"]
    let written =
      aggregate?[path ?? "value"] ?? spec?["aggregate"]
      ?? aggregate.flatMap {
        $0.string == nil ? nil : $0
      }
    var reducer: Reducer?
    if let written {
      let levels = Self.levels(written, fallback: fallback)
      reducer = levels?.day
      periodReducer = levels?.period
      weighsEntries = levels?.entries ?? false
    } else {
      reducer = fallback
    }
    stock =
      declaredStock == "stock"
      || (declaredStock == nil && periodReducer == nil && (reducer == .last || reducer == .first))
    // A stock summed over time is `aggregate_stock_sum`, and the stock's default applies.
    if stock, reducer == .sum { reducer = .last }
    if self.kind == .other {
      reducer = nil
      periodReducer = nil
    }
    self.reducer = reducer
    switch tracker.at(["day", "empty"])?.string {
    case "zero": emptyZero = true
    case "missing": emptyZero = false
    default: emptyZero = limit && !stock && (reducer == .sum || reducer == .count)
    }
    partition = tracker["partition_by"]?.string
    sumOfLasts = stock && (tracker["combine"]?.string ?? "sum_of_lasts") == "sum_of_lasts"

    goals = (tracker["goals"]?.members ?? []).map { member in
      Goal(name: member.key, versions: (member.value.items ?? []).compactMap(GoalVersion.init))
    }
    streak = tracker["streak"].flatMap(Streak.init)
    schedule = tracker["schedule"].map { Schedule($0, units: units) }
    metrics = (tracker["metrics"]?.members ?? []).map { Metric($0.key, $0.value, units: units) }
    computed = (tracker["computed"]?.members ?? []).map { Metric($0.key, $0.value, units: units) }
  }

  /// The same tracker judged by another path, as a goal's `field` names it.
  func judged(by path: String?) -> TrackerRules {
    guard let path, path != (self.path ?? "value") else { return self }
    return TrackerRules(definition, primary: path, units: units)
  }

  /// The rollover a tracker without `day.rollover` takes when the settings give none: the default
  /// of `time.day_starts_at`.
  public static let defaultRollover = ClockTime(secondsSinceMidnight: 4 * 3600)

  static func defaultReducer(_ kind: Kind, stock: Bool, affine: Bool) -> Reducer? {
    switch kind {
    case .check: .any
    case .scale: .mean
    case .occurrence: .count
    case .other: nil
    case .duration, .position: .sum
    case .count, .quantity: stock ? .last : affine ? .mean : .sum
    }
  }

  /// A written reducer or pipeline as the reducer of a day, that of a longer period, and whether a
  /// mean weighs each value; nil when it names a reducer or a weight this reader does not compute.
  /// An entry holds one value, so an `entry` level that keeps a value as it is changes nothing, and
  /// one that does not, such as `count`, stands for the day's reducer when the pipeline names none.
  static func levels(_ written: Value, fallback: Reducer?) -> (
    day: Reducer?, period: Reducer?, entries: Bool
  )? {
    if let name = written.string { return Reducer(rawValue: name).map { ($0, nil, false) } }
    guard written.members != nil else { return nil }
    func level(_ key: String) -> Reducer?? {
      written[key].map { $0.string.flatMap(Reducer.init(rawValue:)) }
    }
    let entry = level("entry")
    let day = level("day")
    let period = level("period")
    if entry == .some(nil) || day == .some(nil) || period == .some(nil) { return nil }
    let kept: Set<Reducer> = [.sum, .min, .max, .mean, .first, .last, .unionDuration]
    if let entry = entry ?? nil, day != nil, !kept.contains(entry) { return nil }
    let dayReducer = (day ?? nil) ?? (entry ?? nil) ?? fallback
    var entries = false
    if let weight = written["weight"] {
      if weight.string == "entry" {
        entries = true
      } else if weight.string != "day", dayReducer == .mean || period == .some(.mean) {
        // A weight by a path or an expression changes only a mean, which is then not computed.
        return nil
      }
    }
    return (dayReducer, period ?? nil, entries)
  }

  /// Days' values combined over a period by the pipeline's period level, each day weighing the
  /// number of values behind it under `weight: entry`, else one; nil when no day has a value.
  func combine(_ days: [(number: Double?, values: Int)]) -> Double? {
    let valued = days.compactMap { day in day.number.map { ($0, Double(day.values)) } }
    guard let period = periodReducer, !valued.isEmpty else { return nil }
    let numbers = valued.map(\.0)
    switch period {
    case .sum, .unionDuration: return numbers.reduce(0, +)
    case .count: return Double(numbers.count)
    case .mean:
      let weights = valued.map { weighsEntries ? $0.1 : 1 }
      let total = weights.reduce(0, +)
      guard total > 0 else { return nil }
      return zip(numbers, weights).reduce(0) { $0 + $1.0 * $1.1 } / total
    case .min: return numbers.min()
    case .max: return numbers.max()
    case .first: return numbers.first
    case .last: return numbers.last
    case .any: return numbers.contains { $0 > 0 } ? 1 : 0
    }
  }

  /// Whether a map anywhere in the definition takes its keys' units from their suffixes.
  static func suffixesUnits(_ value: Value) -> Bool {
    if value["unit_suffix"]?.bool == true { return true }
    return (value.members?.map(\.value) ?? value.items ?? []).contains(where: suffixesUnits)
  }

  /// Temperatures add only as differences, so their fields default to `mean` (`units.md`).
  static func affine(_ unit: String?) -> Bool {
    ["degC", "degF", "K", "°C", "°F"].contains(unit ?? "")
  }

  static func text(_ number: Double) -> String {
    number == number.rounded() && abs(number) < 1e15 ? String(Int(number)) : String(number)
  }
}

/// How one day's or one period's entries reduce to one number, as the format names reducers.
public enum Reducer: String, Sendable, Equatable, Hashable {
  case sum, count, last, first, mean, min, max, any
  /// The length of the union of the sessions' spans, so overlaps count once.
  case unionDuration = "union_duration"
}

/// A goal and its versions, each in force from its `from`.
public struct Goal: Sendable, Equatable {
  public var name: String
  public var versions: [GoalVersion]

  /// The version in force on a day: the last one whose `from` is not after it.
  public func version(on day: Day) -> GoalVersion? {
    versions.last { $0.from <= day }
  }
}

public struct GoalVersion: Sendable, Equatable {
  /// The period a goal judges: a calendar period, or runs of days from an anchor.
  public enum Period: Sendable, Equatable {
    case calendar(UnicordEngine.Period)
    case everyDays(Int, anchor: Day)

    public static let day = Period.calendar(.day)
    public static let week = Period.calendar(.week)
  }

  public enum Comparator: Sendable, Equatable {
    case atLeast(Double)
    case atMost(Double)
    case exactly(Double)
    case between(Double, Double)
  }

  public enum Measure: String, Sendable, Equatable {
    case value, entries, days, distinct, slope
    case minGap = "min_gap"
  }

  public var from: Day
  /// Nil for a period this reader does not read.
  public var period: Period?
  /// Nil when the target is not a number this reader can read.
  public var comparator: Comparator?
  /// The unit a quoted quantity target is written in.
  public var targetUnit: String?
  /// Nil for a measure this reader does not know.
  public var measure: Measure?
  /// The path judged, nil for the primary.
  public var field: String?
  /// The predicate an entry must meet to be judged, nil for every entry.
  public var filter: Predicate?
  /// The partition values judged, nil for every value.
  public var partitions: [String]?
  /// Judged once over every partition value (`scope: pooled`).
  public var pooled: Bool
  public var weekStart: Weekday?
  public var yearStart: MonthDay?
  /// What a day must meet to count for `measure: days`, nil for a day with an eligible entry.
  public var daysMeeting: DaysMeeting?
  /// A closed period short of its target counts in part (`partial_credit`).
  public var partialCredit: Bool
  /// Whether the version uses keys or a predicate this reader does not compute.
  public var unsupported: Bool
  /// The pace line's last day and its value on `from` (`by`, `start_value`), with the unit the
  /// start is written in.
  public var by: Day?
  public var startValue: Double?
  public var startUnit: String?

  /// The days `measure: days` counts (`spec/engine/schedules.md`, Goals that count days).
  public enum DaysMeeting: Sendable, Equatable {
    /// Days on which another goal of the tracker is met.
    case goal(String)
    /// Days whose values meet a day predicate.
    case predicate(DayPredicate)
  }

  init?(_ version: Value) {
    guard let from = version["from"]?.string.flatMap({ Day($0) }) else { return nil }
    self.from = from
    let written = version["period"]
    if let every = written?["every_days"]?.integer, every > 0,
      let anchor = written?["anchor"]?.string.flatMap({ Day($0) })
    {
      period = .everyDays(every, anchor: anchor)
    } else {
      period = UnicordEngine.Period(rawValue: written?.string ?? "day").map(Period.calendar)
    }
    measure = Measure(rawValue: version["measure"]?.string ?? "value")
    field = version["field"]?.string
    pooled = version["scope"]?.string == "pooled"
    partitions = version["for"].map { $0.items?.compactMap(\.string) ?? [$0.string ?? ""] }
    weekStart = version["week_start"]?.string.flatMap { Weekday(word: $0) }
    yearStart = version["year_start"]?.string.flatMap { MonthDay($0) }
    partialCredit = version["partial_credit"]?.bool == true
    let extra = ["expr", "value_of", "universe"]
    unsupported =
      extra.contains { version[$0] != nil } || measure == nil || measure == .slope
      || measure == .minGap
    if let meeting = version["days_meeting"]?.string {
      if meeting.hasPrefix("=") {
        daysMeeting = DayPredicate(meeting).map(DaysMeeting.predicate)
        if daysMeeting == nil { unsupported = true }
      } else {
        daysMeeting = .goal(meeting)
      }
    }
    if let condition = version["where"] {
      filter = condition.string.flatMap(Predicate.init)
      if filter == nil { unsupported = true }
    }
    var unit: String?
    func target(_ value: Value?) -> Double? {
      guard let value else { return nil }
      if let number = value.number { return number }
      guard let text = value.string else { return nil }
      if let seconds = Reading.seconds(text) { return seconds }
      // A quoted quantity keeps its unit, which must be the judged value's.
      let parts = text.split(separator: " ")
      guard parts.count == 2, let number = Reading.decimal(String(parts[0])) else { return nil }
      unit = String(parts[1])
      return number
    }
    if let low = target(version["at_least"]) {
      comparator = .atLeast(low)
    } else if let high = target(version["at_most"]) {
      comparator = .atMost(high)
    } else if let exact = target(version["exactly"]) {
      comparator = .exactly(exact)
    } else if let pair = version["between"]?.items, pair.count == 2,
      let low = target(pair[0]), let high = target(pair[1])
    {
      comparator = .between(low, high)
    }
    targetUnit = unit
    by = version["by"]?.string.flatMap { Day($0) }
    if let written = version["start_value"] {
      unit = nil
      startValue = target(written)
      startUnit = unit
      // A limit's start written as an expression is not computed here.
      if startValue == nil, case .atMost? = comparator, period != .calendar(.lifetime) {
        unsupported = true
      }
    }
  }
}

/// The `where` predicates this reader evaluates: a field that holds (`done`, `not done`), a field
/// compared with a literal (`focus == 'deep'`, `state != 'dnf'`), or a path's number ordered against
/// a number, with a unit it converts from (`value >= 8000`, `distance < 5 km`). An entry without the
/// field, or whose number does not convert, meets no comparison.
public enum Predicate: Sendable, Equatable {
  /// How a path's number is ordered against a literal.
  public enum Order: String, Sendable, Equatable {
    case less = "<"
    case atMost = "<="
    case greater = ">"
    case atLeast = ">="
  }

  case holds(String, negated: Bool)
  case equals(String, String, negated: Bool)
  /// A path, the order, the number and the unit it is written in.
  case compares(String, Order, Double, unit: String?)

  init?(_ text: String) {
    let words = text.split(separator: " ").map(String.init)
    func name(_ word: String) -> Bool {
      guard let first = word.first, first.isLetter, first.isLowercase else { return false }
      return word.allSatisfy { $0.isLowercase || $0.isNumber || $0 == "_" || $0 == "." }
    }
    switch words.count {
    case 1 where name(words[0]): self = .holds(words[0], negated: false)
    case 2 where words[0] == "not" && name(words[1]): self = .holds(words[1], negated: true)
    case 3 where name(words[0]) && (words[1] == "==" || words[1] == "!="):
      var literal = words[2]
      if literal.count >= 2, literal.hasPrefix("'"), literal.hasSuffix("'") {
        literal = String(literal.dropFirst().dropLast())
      } else if !(literal == "true" || literal == "false" || Reading.decimal(literal) != nil) {
        return nil
      }
      self = .equals(words[0], literal, negated: words[1] == "!=")
    case 3...4 where name(words[0]):
      guard let order = Order(rawValue: words[1]),
        let number = Reading.decimal(words[2]) ?? Reading.seconds(words[2])
      else {
        return nil
      }
      self = .compares(words[0], order, number, unit: words.count == 4 ? words[3] : nil)
    default: return nil
    }
  }

  /// Whether the predicate is computed over `rules`' entries: a comparison needs a path whose
  /// number this reader reads, else what it keeps is uncertain.
  func computable(_ rules: TrackerRules) -> Bool {
    guard case .compares(let path, _, _, _) = self else { return true }
    return Self.ordered.contains(rules.judged(by: path).kind)
  }

  /// The kinds whose numbers a comparison orders.
  static let ordered: Set<TrackerRules.Kind> = [.count, .quantity, .scale, .duration]

  func holds(_ reading: Reading, _ rules: TrackerRules) -> Bool {
    switch self {
    case .holds(let name, let negated):
      guard let value = reading.value(of: name, rules) else { return negated }
      return (value != "false") != negated
    case .equals(let name, let literal, let negated):
      guard let value = reading.value(of: name, rules) else { return false }
      let number = Reading.decimal(literal)
      let equal = value == literal || (number != nil && Reading.decimal(value) == number)
      return equal != negated
    case .compares(let path, let order, let literal, let unit):
      let judged = rules.judged(by: path)
      guard Self.ordered.contains(judged.kind) else { return false }
      let read = reading.reading(by: judged)
      guard let value = read.number, !read.foreignUnit else { return false }
      var bound = literal
      if let unit, unit != judged.unit {
        guard let target = judged.unit,
          let converted = judged.units.convert(literal, from: unit, to: target)
        else { return false }
        bound = converted
      }
      switch order {
      case .less: return value < bound
      case .atMost: return value <= bound
      case .greater: return value > bound
      case .atLeast: return value >= bound
      }
    }
  }
}

/// The streak a tracker keeps, as far as this reader computes it (`spec/format/judgement.md`,
/// Streaks; `spec/engine/schedules.md`, Streak units).
public struct Streak: Sendable, Equatable {
  /// What satisfies a unit.
  public enum Threshold: Sendable, Equatable {
    /// An eligible entry with a value or a `done` status.
    case any
    /// A goal of the tracker, met for the unit.
    case goal(String)
    /// A day predicate that holds on a day of the unit.
    case predicate(DayPredicate)
  }

  /// How a skipped or excused unit counts.
  public enum Counting: String, Sendable, Equatable {
    /// Transparent: it neither adds to the run nor breaks it.
    case pause
    /// It adds to the run as a satisfied unit does.
    case extend
    /// It breaks the run.
    case `break`
  }

  /// Nil for a predicate this reader does not evaluate.
  public var threshold: Threshold?
  /// The unit the file writes, nil for the schedule's natural unit.
  public var unit: Period?
  public var skip: Counting
  public var excused: Counting
  public var neverMissTwice: Bool
  public var graceDays: Int
  /// The freezes each calendar period grants; nil when the file writes none.
  public var freezes: Freezes?
  /// False when earned freezes or a threshold this reader does not evaluate decide the streak.
  public var supported: Bool

  /// `freezes: {count, per}`: misses each calendar period may keep the run through.
  public struct Freezes: Sendable, Equatable {
    public var count: Int
    /// A week, a month or a year.
    public var per: Period
  }

  /// The goal a unit must meet, nil for any other threshold.
  public var goal: String? {
    if case .goal(let name) = threshold { return name }
    return nil
  }

  init?(_ streak: Value) {
    guard streak["enabled"]?.bool == true else { return nil }
    neverMissTwice = streak["never_miss_twice"]?.bool ?? false
    graceDays = streak["grace_days"]?.integer ?? 0
    skip = streak["skip"]?.string.flatMap(Counting.init(rawValue:)) ?? .pause
    excused = streak["excused"]?.string.flatMap(Counting.init(rawValue:)) ?? .pause
    let written = streak["threshold"]?.string ?? "any"
    if written == "any" {
      threshold = .any
    } else if written.hasPrefix("goal:") {
      threshold = .goal(String(written.dropFirst(5)))
    } else {
      threshold = DayPredicate(written).map(Threshold.predicate)
    }
    unit = streak["unit"]?.string.flatMap(Period.init(rawValue:))
    var freezesRead = true
    if let written = streak["freezes"] {
      let per = written["per"]?.string.flatMap(Period.init(rawValue:))
      if let count = written["count"]?.integer, count >= 1, let per,
        [.week, .month, .year].contains(per)
      {
        freezes = Freezes(count: count, per: per)
      } else {
        freezesRead = false
      }
    }
    let units: [Period] = [.day, .week, .month]
    supported =
      threshold != nil && freezesRead && units.contains(unit ?? .day) && graceDays >= 0
  }
}

/// A tracker's schedule as far as streaks and Today read it: fixed days (`daily`, `weekdays`,
/// `every_days`, a `due` predicate over `d`), calendar quotas (`count: N, per: week | month`) and
/// intervals (`after_last`, `after_last_days`), each version with its `paused` ranges and
/// `due_window_days`, and a fixed-day version's `at` slots with their `window_minutes`
/// (`spec/engine/schedules.md`). Any other family or modifier leaves it unsupported.
public struct Schedule: Sendable, Equatable {
  public enum Family: Sendable, Equatable {
    /// Due on the weekdays given, every day when nil.
    case days(Set<Weekday>?)
    /// Due on the version's `from` and every `n`th day after it.
    case everyDays(Int)
    /// Due on each day the predicate over `d` holds.
    case predicate(Expression)
    /// Due `count` times in each calendar period.
    case quota(Int, per: Period)
    /// Due a time after the last satisfying entry.
    case interval(Interval)
  }

  /// How long after the last satisfying entry an interval falls due.
  public enum Interval: Sendable, Equatable {
    /// Whole logical days after the entry's day.
    case days(Int)
    /// Seconds after the entry's instant.
    case seconds(Int)
  }

  public struct Version: Sendable, Equatable {
    public var from: Day
    public var family: Family
    public var paused: [DaySpan]
    /// `due_window_days`, nil when the version does not write it.
    public var window: Int?
    /// The `at` slots in clock order, none when the version does not write them.
    public var slots: [ClockTime] = []
    /// `window_minutes`: how far either side of a slot's time an entry is on time.
    public var slotWindowMinutes: Int?
  }

  public var versions: [Version]
  /// False when a version uses a family or modifier this reader does not evaluate.
  public var supported: Bool

  init(_ written: Value, units: Units = Units()) {
    var versions: [Version] = []
    var supported = true
    let modifiers: Set<String> = [
      "from", "daily", "weekdays", "count", "per", "every_days", "due", "after_last",
      "after_last_days", "paused", "due_window_days", "at", "window_minutes",
    ]
    for item in written.items ?? [] {
      guard let from = item["from"]?.string.flatMap({ Day($0) }) else {
        supported = false
        continue
      }
      if (item.members ?? []).contains(where: { !modifiers.contains($0.key) }) { supported = false }
      let paused = (item["paused"]?.items ?? []).compactMap { range -> DaySpan? in
        let ends = (range.items ?? []).compactMap { $0.string.flatMap { Day($0) } }
        return ends.count == 2 ? DaySpan(first: ends[0], last: ends[1]) : nil
      }
      var window: Int?
      if let written = item["due_window_days"] {
        guard let days = written.integer, days >= 0 else {
          supported = false
          continue
        }
        window = days
      }
      guard let family = Self.family(item, units: units) else {
        supported = false
        continue
      }
      var version = Version(from: from, family: family, paused: paused, window: window)
      if let written = item["at"] {
        // Slots on a fixed-day version, each clock once, with a written window.
        let clocks = (written.items ?? []).compactMap { $0.string.flatMap { ClockTime($0) } }
        guard version.unit == .day, window == nil, !clocks.isEmpty,
          clocks.count == written.items?.count, Set(clocks).count == clocks.count,
          let minutes = item["window_minutes"]?.integer, minutes >= 1
        else {
          supported = false
          continue
        }
        version.slots = clocks.sorted()
        version.slotWindowMinutes = minutes
      }
      versions.append(version)
    }
    self.versions = versions.sorted { $0.from < $1.from }
    // One natural unit: every version fixed-day, every version a quota of one period, or every
    // version an interval.
    let units = Set(self.versions.map(\.unit))
    self.supported = supported && !versions.isEmpty && units.count == 1
  }

  /// The frequency a version writes; nil for one this reader does not evaluate, such as a
  /// parameter written as an expression.
  static func family(_ item: Value, units: Units) -> Family? {
    if item["daily"]?.bool == true { return .days(nil) }
    if let days = item["weekdays"]?.items {
      return .days(Set(days.compactMap { $0.string.flatMap { Weekday(word: $0) } }))
    }
    if let count = item["count"]?.integer, count > 0,
      let per = item["per"]?.string.flatMap(Period.init(rawValue:)), per == .week || per == .month
    {
      return .quota(count, per: per)
    }
    if let every = item["every_days"] {
      return every.integer.flatMap { $0 > 0 ? .everyDays($0) : nil }
    }
    if let due = item["due"] {
      return due.string.flatMap { try? Expression.parse($0, units: units.registry) }
        .map(Family.predicate)
    }
    if let days = item["after_last_days"] {
      return days.integer.flatMap { $0 > 0 ? .interval(.days($0)) : nil }
    }
    // A duration of whole days counts logical days; any other counts from the entry's instant.
    guard let text = item["after_last"]?.string, !text.hasPrefix("="),
      let seconds = Reading.seconds(text), seconds >= 1, seconds == seconds.rounded()
    else { return nil }
    if text.dropLast().allSatisfy(\.isNumber), text.last == "d" {
      return .interval(.days(Int(seconds) / 86_400))
    }
    return .interval(.seconds(Int(seconds)))
  }

  /// The version in force on a day: the last one whose `from` is not after it.
  public func version(on day: Day) -> Version? {
    versions.last { $0.from <= day }
  }

  /// The schedule's natural streak unit: a day for fixed days, the period for quotas, nil for
  /// intervals, whose unit is one interval.
  public var unit: Period? {
    versions.first?.unit
  }

  /// Whether every version is an interval.
  public var intervals: Bool {
    guard case .interval? = versions.first?.family else { return false }
    return true
  }
}

extension Schedule.Version {
  var unit: Period? {
    switch family {
    case .days, .everyDays, .predicate: .day
    case .quota(_, let per): per
    case .interval: nil
    }
  }

  /// Whether a fixed-day version is due on `day`; nil for a quota or an interval, and for a
  /// predicate `evaluate` cannot judge. A paused day is not due.
  func due(on day: Day, evaluate: (Expression, Day) -> FormulaValue?) -> Bool? {
    guard day >= from else { return false }
    if paused.contains(where: { $0.contains(day) }) { return false }
    switch family {
    case .days(let weekdays): return weekdays?.contains(day.weekday) ?? true
    case .everyDays(let every): return from.days(to: day) % every == 0
    case .predicate(let expression):
      switch evaluate(expression, day) {
      case .bool(let holds)?: return holds
      case .null?: return false
      default: return nil
      }
    case .quota, .interval: return nil
    }
  }
}

/// A day predicate, written `"= <path> <comparison> <literal>"`: a day meets it when the path's
/// value for the day compares so with the literal (`= value >= 2100 mL`, `= value == true`). A
/// day without a value meets none. Every other expression is one this reader does not evaluate.
public struct DayPredicate: Sendable, Equatable {
  public enum Comparison: String, Sendable, Equatable, CaseIterable {
    case equal = "=="
    case unequal = "!="
    case atLeast = ">="
    case atMost = "<="
    case above = ">"
    case below = "<"
  }

  public var path: String
  public var comparison: Comparison
  /// The literal as a number: `true` is 1 and `false` 0.
  public var number: Double
  /// The literal's unit, when it is a quantity.
  public var unit: String?

  init?(_ text: String) {
    guard text.hasPrefix("= ") else { return nil }
    let words = text.dropFirst(2).split(separator: " ").map(String.init)
    guard (3...4).contains(words.count), let comparison = Comparison(rawValue: words[1]),
      let first = words[0].first, first.isLetter, first.isLowercase,
      words[0].allSatisfy({ $0.isLowercase || $0.isNumber || $0 == "_" || $0 == "." })
    else { return nil }
    path = words[0]
    self.comparison = comparison
    switch words[2] {
    case "true" where words.count == 3: number = 1
    case "false" where words.count == 3: number = 0
    default:
      guard let value = Reading.decimal(words[2]) else { return nil }
      number = value
    }
    unit = words.count == 4 ? words[3] : nil
  }

  /// Whether a day's value meets it, the literal converted to the value's unit; nil when the
  /// units do not convert.
  func holds(_ value: Double?, unit valueUnit: String?, units: Units) -> Bool? {
    guard let value else { return false }
    var literal = number
    if let unit, unit != valueUnit {
      guard let valueUnit, let converted = units.convert(number, from: unit, to: valueUnit) else {
        return nil
      }
      literal = converted
    }
    switch comparison {
    case .equal: return value == literal
    case .unequal: return value != literal
    case .atLeast: return value >= literal
    case .atMost: return value <= literal
    case .above: return value > literal
    case .below: return value < literal
    }
  }
}

/// The units a tracker's values convert through: its own `units`, then `registry.md`'s, then the
/// built-in registry. Two compare equal when their written scopes do.
public struct Units: Sendable, Equatable {
  public let registry: UnitRegistry
  private let scopes: [Value?]

  public init(tracker: Value? = nil, registry: Value? = nil) {
    scopes = [tracker, registry]
    self.registry =
      tracker == nil && registry == nil ? .builtIn : UnitRegistry.builtIn.defining(scopes)
  }

  /// `value` in `from` converted to `to`; nil when they do not convert.
  public func convert(_ value: Double, from: String, to: String) -> Double? {
    registry.convert(value, from: from, to: to)
  }

  public static func == (lhs: Units, rhs: Units) -> Bool {
    lhs.scopes == rhs.scopes
  }
}

/// A metric a tracker declares (`spec/format/expressions.md`, Where formulas live): its formula as
/// parsed, the level it is evaluated at, and how it is shown.
public struct Metric: Sendable, Equatable {
  public enum Level: String, Sendable, Equatable {
    case day, period, now
  }

  public var name: String
  public var formula: String
  /// Nil when the formula does not parse; its value is then uncertain.
  public var expression: Expression?
  public var level: Level
  /// The bucket a `now` metric reads, as of now; nil for the lifetime.
  public var period: Period?
  public var precision: Int?
  public var label: String?

  init(_ name: String, _ value: Value, units: Units) {
    self.name = name
    formula = value.string ?? value["formula"]?.string ?? ""
    expression = try? Expression.parse(formula, units: units.registry)
    level = value["level"]?.string.flatMap(Level.init(rawValue:)) ?? .period
    period = value["period"]?.string.flatMap(Period.init(rawValue:))
    precision = value["precision"]?.integer
    label = value["label"]?.string
  }
}
