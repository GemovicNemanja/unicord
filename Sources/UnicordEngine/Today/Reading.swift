import UnicordFormat

/// What one entry contributes to its day: its headline number, its span for a session, and
/// whether it satisfies a day (`spec/format/fields.md`, Kinds and Statuses; `entries.md`, Time).
public struct Reading: Sendable, Equatable {
  public var day: Day
  /// The headline value; nil when the entry has none, which is missing and never zero.
  public var number: Double?
  /// The span of a session, in milliseconds since 1970.
  public var span: Range<Int>?
  /// The value is written in a unit other than the tracker's: it is left out, and the day's
  /// number is uncertain.
  public var foreignUnit = false
  /// The value needs what this reader does not compute, such as an earlier reading of a position:
  /// it is left out, and the day's number is uncertain.
  public var unknown = false
  /// A status that does not satisfy a day: `failed`, `skipped`, `excused` or `na`.
  public var failed = false
  /// The status the entry holds, when it holds one: `done`, `partial`, `failed`, `skipped`,
  /// `excused` or `na`.
  public var status: String?
  /// The entry was recorded after its day ended (`PLAN.md` §3.5): its id's time falls after the
  /// day's window.
  public var backfill = false
  /// The line read, so a goal can judge another of its paths or filter by its fields.
  public var entry: EntryLine?
  /// The instant the entry was written for: a point's time or a session's start, in
  /// milliseconds since 1970; nil for an entry without a time.
  public var instant: Int?

  public init(day: Day, number: Double? = nil, span: Range<Int>? = nil) {
    self.day = day
    self.number = number
    self.span = span
  }

  /// Reads an entry written under `day`'s heading of a log whose days `boundary` sets; `now` ends
  /// a session still running.
  public init(
    _ line: EntryLine, day: Day, boundary: DayBoundary, rules: TrackerRules, now: Instant
  ) {
    self.day = day
    span = Self.span(line.when, day: day, boundary: boundary, now: now)
    entry = line
    if case .point(let stamp) = line.when {
      instant = Self.instant(stamp, day: day, boundary: boundary)
    } else {
      instant = span?.lowerBound
    }
    if let recorded = line.id.flatMap(ULID.milliseconds(of:)) {
      backfill = recorded >= boundary.window(of: day).end.milliseconds
    }
    read(line, rules: rules)
  }

  /// The same entry read under other rules, as a goal judging another path reads it.
  func reading(by rules: TrackerRules) -> Reading {
    var reading = Reading(day: day, span: span)
    reading.backfill = backfill
    reading.instant = instant
    if let entry {
      reading.entry = entry
      reading.read(entry, rules: rules)
    }
    return reading
  }

  private mutating func read(_ line: EntryLine, rules: TrackerRules) {
    let positional = line.values.filter { !$0.hasPrefix("[[") }
    if let first = positional.first, Self.statuses.contains(first) {
      status = first
      failed = first != "done" && first != "partial"
    }
    if let path = rules.path {
      if path == "dur" {
        number = span.map { Double($0.count) / 1000 } ?? line.field("dur").flatMap(Self.seconds)
      } else if let written = line.field(path) {
        read(written.split(separator: " ").map(String.init), rules: rules)
      }
      return
    }
    read(positional, rules: rules)
  }

  /// The written value of a path on this entry: a named field, the positional link's slug, or the
  /// field's default; nil when the entry has none.
  func value(of path: String, _ rules: TrackerRules) -> String? {
    guard let entry else { return nil }
    if let written = entry.field(path) { return written }
    if path == "value", rules.path == nil, let number {
      // The positional value: a check reads as `true` or `false`.
      return rules.kind == .check ? (number > 0 ? "true" : "false") : Self.text(number)
    }
    if path == rules.positionalLink, let link = entry.words.first(where: { $0.hasPrefix("[[") }) {
      return Self.slug(link)
    }
    return rules.defaults[path]
  }

  /// The statuses an entry may hold in place of a value (`spec/format/fields.md`, Statuses).
  static let statuses: Set<String> = ["done", "partial", "failed", "skipped", "excused", "na"]

  static func text(_ number: Double) -> String {
    number == number.rounded() && abs(number) < 1e15 ? String(Int(number)) : String(number)
  }

  /// The slug a link names: `[[slug#^id|text]]` is `slug`.
  static func slug(_ link: String) -> String {
    let inner = link.dropFirst(2).prefix { $0 != "]" && $0 != "|" && $0 != "#" }
    return String(inner)
  }

  private mutating func read(_ words: [String], rules: TrackerRules) {
    guard let first = words.first else { return }
    switch first {
    case "done": number = rules.kind == .check ? 1 : nil
    case "failed", "skipped", "excused", "na":
      failed = true
      if rules.kind == .check, first == "failed" { number = 0 }
    case "partial", "?": break
    default:
      switch rules.kind {
      case .check: number = first == "true" ? 1 : first == "false" ? 0 : nil
      case .duration: number = Self.seconds(first)
      case .position: readPosition(first)
      case .count, .quantity, .scale:
        number = Self.decimal(first)
        if words.count > 1, let unit = rules.unit, words[1] != unit, let written = number {
          // A unit that converts counts in the tracker's, its own units included; any other is
          // left out, uncertain.
          number = rules.units.convert(written, from: words[1], to: unit)
          foreignUnit = number == nil
        }
      case .occurrence, .other: break
      }
    }
  }

  /// A position's change: `a..b` is `b - a`. A reading that starts from the previous one, `..b`
  /// or a single number, needs the run's history, which this reader does not keep.
  private mutating func readPosition(_ word: String) {
    guard let range = word.firstRange(of: "..") else {
      unknown = Self.decimal(word) != nil
      return
    }
    guard let low = Self.decimal(String(word[..<range.lowerBound])),
      let high = Self.decimal(String(word[range.upperBound...]))
    else {
      unknown = !word[range.upperBound...].isEmpty
      return
    }
    // A reading below the previous one depends on `backwards`, which reads the run.
    if high >= low { number = high - low } else { unknown = true }
  }

  /// A number written as decimal digits with an optional sign and fraction; nil for anything
  /// else, `inf`, `nan`, hexadecimal and exponents included, and for a value too large to be finite.
  public static func decimal(_ text: String) -> Double? {
    var digits = Substring(text)
    if digits.first == "-" || digits.first == "+" { digits = digits.dropFirst() }
    let parts = digits.split(separator: ".", omittingEmptySubsequences: false)
    guard (1...2).contains(parts.count),
      parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { ("0"..."9").contains($0) } }),
      let value = Double(text), value.isFinite
    else { return nil }
    return value
  }

  /// A written duration (`1h30m`, `45m`, `90s`, `2d`) in seconds; nil when it is not one.
  public static func seconds(_ text: String) -> Double? {
    var total = 0.0
    var digits = ""
    var any = false
    for character in text {
      if character.isNumber || character == "." {
        digits.append(character)
        continue
      }
      let factor: Double? =
        switch character {
        case "d": 86_400
        case "h": 3_600
        case "m": 60
        case "s": 1
        default: nil
        }
      guard let factor, let amount = decimal(digits) else { return nil }
      total += amount * factor
      digits = ""
      any = true
    }
    return any && digits.isEmpty && total.isFinite ? total : nil
  }

  /// The instants, in milliseconds, a span filed under `day` covers: each clock placed in `day`
  /// as `boundary` says, the end the first instant after the start with its wall-clock time, an
  /// open end at `now`. Nil for a point, a span without a start, or one that ends before it starts.
  public static func span(
    _ when: EntryLine.When?, day: Day, boundary: DayBoundary, now: Instant
  )
    -> Range<Int>?
  {
    guard case .span(let first?, let last) = when,
      let start = instant(first, day: day, boundary: boundary)
    else { return nil }
    var end = last.flatMap { instant($0, day: day, boundary: boundary) } ?? now.milliseconds
    // The end is the first instant after the start with its wall-clock time.
    while last != nil, last?.date == nil, end <= start { end += 86_400_000 }
    return end > start ? start..<end : nil
  }

  static func instant(_ stamp: EntryLine.Stamp, day: Day, boundary: DayBoundary) -> Int? {
    guard let clock = ClockTime(hour: stamp.hour, minute: stamp.minute, second: stamp.second)
    else { return nil }
    let offset = stamp.offset.flatMap(offsetSeconds)
    if let date = stamp.date.flatMap({ Day($0) }) {
      if let offset { return Instant(day: date, time: clock, offsetSeconds: offset).milliseconds }
      return boundary.zone.resolve(date, clock).settled.milliseconds
    }
    return boundary.resolve(clock, offsetSeconds: offset, under: day).settled.milliseconds
  }

  static func offsetSeconds(_ text: String) -> Int? {
    if text == "Z" { return 0 }
    let sign = text.hasPrefix("-") ? -1 : 1
    let parts = text.dropFirst().split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2 else { return nil }
    return sign * (parts[0] * 3600 + parts[1] * 60)
  }
}
